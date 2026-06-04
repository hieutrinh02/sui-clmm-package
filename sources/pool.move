module sui_clmm_package::pool;

use sui::balance::{Self, Balance};
use sui::coin::{Self, Coin};
use sui::table::Table;
use sui_clmm_package::clmm_math;
use sui_clmm_package::errors;
use sui_clmm_package::position::{Self, Position};
use sui_clmm_package::signed_math::{Self, I128};
use sui_clmm_package::tick;
use sui_clmm_package::tick_bitmap;
use sui_clmm_package::tick_math;

/// Shared CLMM pool. Balances are vault custody only; price and active liquidity are tracked by sqrt price, current tick, initialized ticks, and liquidity.
public struct Pool<phantom X, phantom Y> has key {
    id: UID,
    fee_bps: u64,
    tick_spacing: u32,
    max_liquidity_per_tick: u128,
    sqrt_price_x64: u128,
    current_tick: u32,
    liquidity: u128,
    fee_growth_global_x_x128: u256,
    fee_growth_global_y_x128: u256,
    balance_x: Balance<X>,
    balance_y: Balance<Y>,
    ticks: Table<u32, tick::TickInfo>,
    tick_bitmap: Table<u32, u256>,
}

/// Construct a new Pool object.
public(package) fun new<X, Y>(
    fee_bps: u64,
    tick_spacing: u32,
    max_liquidity_per_tick: u128,
    sqrt_price_x64: u128,
    ctx: &mut TxContext,
): (ID, u32) {
    // Validate initial state
    assert!(sqrt_price_x64 > 0, errors::invalid_sqrt_price());
    let current_tick = tick_math::tick_at_sqrt_price_x64(sqrt_price_x64);
    assert!(tick_math::is_valid_tick(current_tick), errors::invalid_tick());

    // Create pool
    let pool = Pool<X, Y> {
        id: object::new(ctx),
        fee_bps,
        tick_spacing,
        max_liquidity_per_tick,
        sqrt_price_x64,
        current_tick,
        liquidity: 0,
        fee_growth_global_x_x128: 0,
        fee_growth_global_y_x128: 0,
        balance_x: balance::zero(),
        balance_y: balance::zero(),
        ticks: tick::new(ctx),
        tick_bitmap: tick_bitmap::new(ctx),
    };
    let pool_id = object::id(&pool);

    // Share pool
    transfer::share_object(pool);

    // Return shared pool metadata
    (pool_id, current_tick)
}

/// Modify a position in the pool.
public(package) fun modify_position<X, Y>(
    pool: &mut Pool<X, Y>,
    position: &mut Position<X, Y>,
    liquidity_delta: I128,
): (u64, u64) {
    // Validate input
    assert!(position::pool_id(position) == object::id(pool), errors::wrong_pool());
    let tick_lower = position::tick_lower(position);
    let tick_upper = position::tick_upper(position);
    tick_math::assert_valid_range(tick_lower, tick_upper, pool.tick_spacing);

    // Update range ticks
    let liquidity_abs = signed_math::value_i128(liquidity_delta);
    let mut flipped_lower = false;
    let mut flipped_upper = false;
    if (liquidity_abs > 0) {
        flipped_lower =
            tick::update(
                &mut pool.ticks,
                tick_lower,
                pool.current_tick,
                liquidity_delta,
                pool.fee_growth_global_x_x128,
                pool.fee_growth_global_y_x128,
                false,
                pool.max_liquidity_per_tick,
            );
        flipped_upper =
            tick::update(
                &mut pool.ticks,
                tick_upper,
                pool.current_tick,
                liquidity_delta,
                pool.fee_growth_global_x_x128,
                pool.fee_growth_global_y_x128,
                true,
                pool.max_liquidity_per_tick,
            );
        if (flipped_lower) {
            tick_bitmap::flip_tick(&mut pool.tick_bitmap, tick_lower, pool.tick_spacing);
        };
        if (flipped_upper) {
            tick_bitmap::flip_tick(&mut pool.tick_bitmap, tick_upper, pool.tick_spacing);
        };
    };

    // Snapshot fee growth inside
    let (fee_growth_inside_x_x128, fee_growth_inside_y_x128) = tick::get_fee_growth_inside(
        &pool.ticks,
        tick_lower,
        tick_upper,
        pool.current_tick,
        pool.fee_growth_global_x_x128,
        pool.fee_growth_global_y_x128,
    );

    // Update position fee and liquidity accounting
    position::update(
        position,
        liquidity_delta,
        fee_growth_inside_x_x128,
        fee_growth_inside_y_x128,
    );

    // Clear empty tick data after position accounting.
    if (signed_math::is_negative_i128(liquidity_delta)) {
        if (flipped_lower) {
            tick::clear(&mut pool.ticks, tick_lower);
        };
        if (flipped_upper) {
            tick::clear(&mut pool.ticks, tick_upper);
        };
    };

    // Compute required token amounts
    let round_up_amount = !signed_math::is_negative_i128(liquidity_delta);
    let sqrt_price_lower_x64 = tick_math::sqrt_price_at_tick_x64(tick_lower);
    let sqrt_price_upper_x64 = tick_math::sqrt_price_at_tick_x64(tick_upper);
    let (amount_x, amount_y) = if (liquidity_abs == 0) {
        (0, 0)
    } else if (pool.current_tick < tick_lower) {
        (
            clmm_math::amount_x_delta(
                sqrt_price_lower_x64,
                sqrt_price_upper_x64,
                liquidity_abs,
                round_up_amount,
            ),
            0,
        )
    } else if (pool.current_tick < tick_upper) {
        // Update active liquidity.
        pool.liquidity =
            signed_math::add_delta_u128(
                pool.liquidity,
                liquidity_delta,
                errors::invalid_liquidity(),
            );
        (
            clmm_math::amount_x_delta(
                pool.sqrt_price_x64,
                sqrt_price_upper_x64,
                liquidity_abs,
                round_up_amount,
            ),
            clmm_math::amount_y_delta(
                sqrt_price_lower_x64,
                pool.sqrt_price_x64,
                liquidity_abs,
                round_up_amount,
            ),
        )
    } else {
        (
            0,
            clmm_math::amount_y_delta(
                sqrt_price_lower_x64,
                sqrt_price_upper_x64,
                liquidity_abs,
                round_up_amount,
            ),
        )
    };

    // Return required deposit or principal amounts
    (amount_x, amount_y)
}

/// Execute an exact-input X->Y CLMM swap and return output, refund, consumed input, output amount, and fee amount.
public(package) fun swap_x_for_y<X, Y>(
    pool: &mut Pool<X, Y>,
    coin_in: Coin<X>,
    sqrt_price_limit_x64: u128,
    ctx: &mut TxContext,
): (Coin<Y>, Coin<X>, u64, u64, u64) {
    // Read input amount
    let amount_in = coin::value(&coin_in);

    // Execute core swap
    let (amount_out, fee_amount, amount_remaining) = swap(
        pool,
        true,
        amount_in,
        sqrt_price_limit_x64,
    );
    let amount_consumed = amount_in - amount_remaining;

    // Transfer balances
    let refund_coin = deposit_consumed_x(pool, coin_in, amount_consumed, ctx);
    let coin_out = coin::take(&mut pool.balance_y, amount_out, ctx);

    // Return result
    (coin_out, refund_coin, amount_consumed, amount_out, fee_amount)
}

/// Execute an exact-input Y->X CLMM swap and return output, refund, consumed input, output amount, and fee amount.
public(package) fun swap_y_for_x<X, Y>(
    pool: &mut Pool<X, Y>,
    coin_in: Coin<Y>,
    sqrt_price_limit_x64: u128,
    ctx: &mut TxContext,
): (Coin<X>, Coin<Y>, u64, u64, u64) {
    // Read input amount
    let amount_in = coin::value(&coin_in);

    // Execute core swap
    let (amount_out, fee_amount, amount_remaining) = swap(
        pool,
        false,
        amount_in,
        sqrt_price_limit_x64,
    );
    let amount_consumed = amount_in - amount_remaining;

    // Transfer balances
    let refund_coin = deposit_consumed_y(pool, coin_in, amount_consumed, ctx);
    let coin_out = coin::take(&mut pool.balance_x, amount_out, ctx);

    // Return result
    (coin_out, refund_coin, amount_consumed, amount_out, fee_amount)
}

/// Execute the core swap state transition. Coin custody stays in typed wrappers.
fun swap<X, Y>(
    pool: &mut Pool<X, Y>,
    zero_for_one: bool,
    amount_in: u64,
    sqrt_price_limit_x64: u128,
): (u64, u64, u64) {
    // Validate input
    assert!(amount_in > 0, errors::invalid_amount());
    assert!(pool.liquidity > 0, errors::insufficient_liquidity());

    // Validate price limit
    let min_sqrt_price_x64 = tick_math::min_sqrt_price_x64();
    let max_sqrt_price_x64 = tick_math::max_sqrt_price_x64();
    if (zero_for_one) {
        assert!(
            sqrt_price_limit_x64 < pool.sqrt_price_x64 && sqrt_price_limit_x64 > min_sqrt_price_x64,
            errors::invalid_sqrt_price(),
        );
    } else {
        assert!(
            sqrt_price_limit_x64 > pool.sqrt_price_x64 && sqrt_price_limit_x64 < max_sqrt_price_x64,
            errors::invalid_sqrt_price(),
        );
    };

    // Initialize swap state
    let mut amount_remaining = amount_in;
    let mut amount_out = 0;
    let mut fee_amount = 0;

    // Run swap loop
    while (
        amount_remaining > 0
            && if (zero_for_one) {
                pool.sqrt_price_x64 > sqrt_price_limit_x64
            } else {
                pool.sqrt_price_x64 < sqrt_price_limit_x64
            }
    ) {
        let (has_next_tick, next_tick) = if (zero_for_one) {
            tick_bitmap::next_below(&pool.tick_bitmap, pool.current_tick, pool.tick_spacing)
        } else {
            tick_bitmap::next_above(&pool.tick_bitmap, pool.current_tick, pool.tick_spacing)
        };
        let next_tick_price = if (has_next_tick) {
            tick_math::sqrt_price_at_tick_x64(next_tick)
        } else {
            sqrt_price_limit_x64
        };
        let target_price = if (zero_for_one) {
            if (sqrt_price_limit_x64 > next_tick_price) {
                sqrt_price_limit_x64
            } else {
                next_tick_price
            }
        } else {
            if (sqrt_price_limit_x64 < next_tick_price) {
                sqrt_price_limit_x64
            } else {
                next_tick_price
            }
        };
        let sqrt_price_start_x64 = pool.sqrt_price_x64;
        let (next_price, step_in, step_out, step_fee) = clmm_math::compute_swap_step(
            sqrt_price_start_x64,
            target_price,
            pool.liquidity,
            amount_remaining,
            pool.fee_bps,
        );
        if (step_in == 0 && step_out == 0 && step_fee == 0) {
            break
        };

        // Apply step price, input, output, and fees
        pool.sqrt_price_x64 = next_price;
        amount_remaining = amount_remaining - step_in - step_fee;
        amount_out = amount_out + step_out;
        fee_amount = fee_amount + step_fee;

        // Accrue fee growth.
        if (pool.liquidity > 0 && step_fee > 0) {
            if (zero_for_one) {
                pool.fee_growth_global_x_x128 =
                    pool.fee_growth_global_x_x128 + (((step_fee as u256) << 128) / (pool.liquidity as u256));
            } else {
                pool.fee_growth_global_y_x128 =
                    pool.fee_growth_global_y_x128 + (((step_fee as u256) << 128) / (pool.liquidity as u256));
            };
        };

        // Shift tick
        if (has_next_tick && next_price == next_tick_price) {
            let net = tick::cross(
                &mut pool.ticks,
                next_tick,
                pool.fee_growth_global_x_x128,
                pool.fee_growth_global_y_x128,
            );
            let liquidity_delta = if (zero_for_one) {
                signed_math::negate_i128(net)
            } else {
                net
            };
            pool.liquidity =
                signed_math::add_delta_u128(
                    pool.liquidity,
                    liquidity_delta,
                    errors::invalid_liquidity(),
                );
            pool.current_tick = if (zero_for_one) {
                if (next_tick == 0) { 0 } else { next_tick - 1 }
            } else {
                next_tick
            };
        } else if (next_price != sqrt_price_start_x64) {
            pool.current_tick = tick_math::tick_at_sqrt_price_x64(next_price);
        };
    };

    // Return result
    (amount_out, fee_amount, amount_remaining)
}

/// Return the pool object ID.
public fun id<X, Y>(pool: &Pool<X, Y>): ID {
    object::id(pool)
}

/// Return the pool fee in basis points.
public fun fee_bps<X, Y>(pool: &Pool<X, Y>): u64 {
    pool.fee_bps
}

/// Return the pool tick spacing.
public fun tick_spacing<X, Y>(pool: &Pool<X, Y>): u32 {
    pool.tick_spacing
}

/// Return the max liquidity allowed per initialized tick.
public fun max_liquidity_per_tick<X, Y>(pool: &Pool<X, Y>): u128 {
    pool.max_liquidity_per_tick
}

/// Return the current Q64 sqrt price.
public fun sqrt_price_x64<X, Y>(pool: &Pool<X, Y>): u128 {
    pool.sqrt_price_x64
}

/// Return the current encoded tick.
public fun current_tick<X, Y>(pool: &Pool<X, Y>): u32 {
    pool.current_tick
}

/// Return currently active liquidity.
public fun liquidity<X, Y>(pool: &Pool<X, Y>): u128 {
    pool.liquidity
}

/// Return global fee growth for token X in X128 precision.
public fun fee_growth_global_x_x128<X, Y>(pool: &Pool<X, Y>): u256 {
    pool.fee_growth_global_x_x128
}

/// Return global fee growth for token Y in X128 precision.
public fun fee_growth_global_y_x128<X, Y>(pool: &Pool<X, Y>): u256 {
    pool.fee_growth_global_y_x128
}

/// Return token X vault balance.
public fun balance_x<X, Y>(pool: &Pool<X, Y>): u64 {
    balance::value(&pool.balance_x)
}

/// Return token Y vault balance.
public fun balance_y<X, Y>(pool: &Pool<X, Y>): u64 {
    balance::value(&pool.balance_y)
}

/// Deposit both pool assets into the pool vault balances.
public(package) fun deposit<X, Y>(pool: &mut Pool<X, Y>, coin_x: Coin<X>, coin_y: Coin<Y>) {
    coin::put(&mut pool.balance_x, coin_x);
    coin::put(&mut pool.balance_y, coin_y);
}

/// Withdraw owed position tokens from the pool vault balances.
public(package) fun withdraw<X, Y>(
    pool: &mut Pool<X, Y>,
    amount_x: u64,
    amount_y: u64,
    ctx: &mut TxContext,
): (Coin<X>, Coin<Y>) {
    // Take coins from vaults
    let coin_x = coin::take(&mut pool.balance_x, amount_x, ctx);
    let coin_y = coin::take(&mut pool.balance_y, amount_y, ctx);

    // Return coins
    (coin_x, coin_y)
}

/// Deposit only the consumed X input into the pool and return the unused refund coin.
fun deposit_consumed_x<X, Y>(
    pool: &mut Pool<X, Y>,
    mut coin_in: Coin<X>,
    amount_consumed: u64,
    ctx: &mut TxContext,
): Coin<X> {
    let amount_in = coin::value(&coin_in);
    if (amount_consumed == 0) {
        coin_in
    } else if (amount_consumed == amount_in) {
        coin::put(&mut pool.balance_x, coin_in);
        coin::zero<X>(ctx)
    } else {
        let consumed_coin = coin::split(&mut coin_in, amount_consumed, ctx);
        coin::put(&mut pool.balance_x, consumed_coin);
        coin_in
    }
}

/// Deposit only the consumed Y input into the pool and return the unused refund coin.
fun deposit_consumed_y<X, Y>(
    pool: &mut Pool<X, Y>,
    mut coin_in: Coin<Y>,
    amount_consumed: u64,
    ctx: &mut TxContext,
): Coin<Y> {
    let amount_in = coin::value(&coin_in);
    if (amount_consumed == 0) {
        coin_in
    } else if (amount_consumed == amount_in) {
        coin::put(&mut pool.balance_y, coin_in);
        coin::zero<Y>(ctx)
    } else {
        let consumed_coin = coin::split(&mut coin_in, amount_consumed, ctx);
        coin::put(&mut pool.balance_y, consumed_coin);
        coin_in
    }
}
