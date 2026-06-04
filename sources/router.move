module sui_clmm_package::router;

use sui::coin::{Self, Coin};
use sui_clmm_package::errors;
use sui_clmm_package::events;
use sui_clmm_package::pool::{Self, Pool};
use sui_clmm_package::position::{Self, Position};
use sui_clmm_package::signed_math;

/// Deposit liquidity into a tick range and mint an owned Position object to the recipient. This router owns user-facing liquidity entrypoints.
entry fun mint_position<X, Y>(
    pool: &mut Pool<X, Y>,
    coin_x: Coin<X>,
    coin_y: Coin<Y>,
    tick_lower: u32,
    tick_upper: u32,
    liquidity_delta: u128,
    recipient: address,
    ctx: &mut TxContext,
) {
    // Validate liquidity
    assert!(liquidity_delta > 0, errors::invalid_liquidity());

    // Create position
    let pool_id = pool::id(pool);
    let mut position = position::mint<X, Y>(pool_id, tick_lower, tick_upper, ctx);
    let position_id = position::id(&position);

    // Update pool
    let (amount_x, amount_y) = pool::modify_position(
        pool,
        &mut position,
        signed_math::new_i128(liquidity_delta, false),
    );
    let (deposit_x, refund_x) = split_required(coin_x, amount_x, ctx);
    let (deposit_y, refund_y) = split_required(coin_y, amount_y, ctx);
    pool::deposit(pool, deposit_x, deposit_y);

    // Transfer position and refunds
    transfer::public_transfer(position, recipient);
    transfer_or_destroy_zero(refund_x, ctx.sender());
    transfer_or_destroy_zero(refund_y, ctx.sender());

    // Emit event
    events::emit_position_minted<X, Y>(
        pool_id,
        position_id,
        recipient,
        tick_lower,
        tick_upper,
        liquidity_delta,
        amount_x,
        amount_y,
    );
}

/// Decrease liquidity for an owned Position and accrue principal plus fees into the position's owed-token counters.
entry fun decrease_liquidity<X, Y>(
    pool: &mut Pool<X, Y>,
    position: &mut Position<X, Y>,
    liquidity_delta: u128,
) {
    // Validate input
    assert!(liquidity_delta > 0, errors::invalid_liquidity());
    assert!(position::pool_id(position) == pool::id(pool), errors::wrong_pool());

    // Modify pool
    let liquidity_delta_signed = signed_math::new_i128(liquidity_delta, true);
    let position_id = position::id(position);
    let (amount_x, amount_y) = pool::modify_position(pool, position, liquidity_delta_signed);

    // Credit principal owed from removed liquidity
    position::credit_owed(position, amount_x, amount_y);

    // Emit event
    events::emit_position_modified<X, Y>(
        pool::id(pool),
        position_id,
        liquidity_delta,
        true,
        amount_x,
        amount_y,
    );
}

/// Increase liquidity for an owned Position using the existing tick range.
entry fun increase_liquidity<X, Y>(
    pool: &mut Pool<X, Y>,
    position: &mut Position<X, Y>,
    coin_x: Coin<X>,
    coin_y: Coin<Y>,
    liquidity_delta: u128,
    ctx: &mut TxContext,
) {
    // Validate input
    assert!(liquidity_delta > 0, errors::invalid_liquidity());
    assert!(position::pool_id(position) == pool::id(pool), errors::wrong_pool());

    // Modify pool
    let liquidity_delta_signed = signed_math::new_i128(liquidity_delta, false);
    let position_id = position::id(position);
    let (amount_x, amount_y) = pool::modify_position(pool, position, liquidity_delta_signed);
    let (deposit_x, refund_x) = split_required(coin_x, amount_x, ctx);
    let (deposit_y, refund_y) = split_required(coin_y, amount_y, ctx);
    pool::deposit(pool, deposit_x, deposit_y);

    // Transfer refunds
    transfer_or_destroy_zero(refund_x, ctx.sender());
    transfer_or_destroy_zero(refund_y, ctx.sender());

    // Emit event
    events::emit_position_modified<X, Y>(
        pool::id(pool),
        position_id,
        liquidity_delta,
        false,
        amount_x,
        amount_y,
    );
}

/// Burn all active liquidity from an owned Position. The Position object is retained so owed tokens can be collected by a later collect flow.
entry fun burn_liquidity<X, Y>(pool: &mut Pool<X, Y>, position: &mut Position<X, Y>) {
    // Validate position
    assert!(position::pool_id(position) == pool::id(pool), errors::wrong_pool());

    // Decrease all liquidity
    let liquidity_delta = position::liquidity(position);
    decrease_liquidity(pool, position, liquidity_delta);
}

/// Poke an owned Position to accrue fees without changing its liquidity.
entry fun poke_position<X, Y>(pool: &mut Pool<X, Y>, position: &mut Position<X, Y>) {
    // Validate position
    assert!(position::pool_id(position) == pool::id(pool), errors::wrong_pool());

    // Modify pool with zero liquidity delta
    let liquidity_delta = signed_math::zero_i128();
    let position_id = position::id(position);
    let (amount_x, amount_y) = pool::modify_position(pool, position, liquidity_delta);

    // Emit event
    events::emit_position_modified<X, Y>(
        pool::id(pool),
        position_id,
        0,
        false,
        amount_x,
        amount_y,
    );
}

/// Collect owed tokens from an owned Position.
entry fun collect_position<X, Y>(
    pool: &mut Pool<X, Y>,
    position: &mut Position<X, Y>,
    amount_x_requested: u64,
    amount_y_requested: u64,
    recipient: address,
    ctx: &mut TxContext,
) {
    // Validate position
    assert!(position::pool_id(position) == pool::id(pool), errors::wrong_pool());

    // Collect owed amounts
    let position_id = position::id(position);
    let (amount_x, amount_y) = position::collect(position, amount_x_requested, amount_y_requested);
    let (coin_x, coin_y) = pool::withdraw(pool, amount_x, amount_y, ctx);

    // Transfer output
    transfer_or_destroy_zero(coin_x, recipient);
    transfer_or_destroy_zero(coin_y, recipient);

    // Emit event
    events::emit_collect<X, Y>(
        pool::id(pool),
        position_id,
        recipient,
        amount_x,
        amount_y,
    );
}

/// Close an empty Position object after liquidity is burned and owed tokens are collected.
entry fun close_position<X, Y>(position: Position<X, Y>) {
    // Burn empty position
    position::burn_empty(position);
}

/// Swap an exact amount of X for Y through the CLMM pool, respecting a minimum output and sqrt price limit.
entry fun swap_exact_x_for_y<X, Y>(
    pool: &mut Pool<X, Y>,
    coin_in: Coin<X>,
    min_amount_out: u64,
    sqrt_price_limit_x64: u128,
    recipient: address,
    ctx: &mut TxContext,
) {
    // Execute swap
    let (coin_out, refund_coin, amount_in, amount_out, fee_amount) = pool::swap_x_for_y(
        pool,
        coin_in,
        sqrt_price_limit_x64,
        ctx,
    );

    // Validate output
    assert!(amount_out >= min_amount_out, errors::slippage());

    // Transfer output and refund
    transfer::public_transfer(coin_out, recipient);
    transfer_or_destroy_zero(refund_coin, ctx.sender());

    // Emit event
    events::emit_swap<X, Y>(
        pool::id(pool),
        ctx.sender(),
        true,
        amount_in,
        amount_out,
        fee_amount,
        pool::sqrt_price_x64(pool),
        pool::liquidity(pool),
        pool::current_tick(pool),
    );
}

/// Swap an exact amount of Y for X through the CLMM pool, respecting a minimum output and sqrt price limit.
entry fun swap_exact_y_for_x<X, Y>(
    pool: &mut Pool<X, Y>,
    coin_in: Coin<Y>,
    min_amount_out: u64,
    sqrt_price_limit_x64: u128,
    recipient: address,
    ctx: &mut TxContext,
) {
    // Execute swap
    let (coin_out, refund_coin, amount_in, amount_out, fee_amount) = pool::swap_y_for_x(
        pool,
        coin_in,
        sqrt_price_limit_x64,
        ctx,
    );

    // Validate output
    assert!(amount_out >= min_amount_out, errors::slippage());

    // Transfer output and refund
    transfer::public_transfer(coin_out, recipient);
    transfer_or_destroy_zero(refund_coin, ctx.sender());

    // Emit event
    events::emit_swap<X, Y>(
        pool::id(pool),
        ctx.sender(),
        false,
        amount_in,
        amount_out,
        fee_amount,
        pool::sqrt_price_x64(pool),
        pool::liquidity(pool),
        pool::current_tick(pool),
    );
}

/// Split a user coin into the amount required by the pool and the unused refund coin.
fun split_required<T>(
    mut coin: Coin<T>,
    amount_required: u64,
    ctx: &mut TxContext,
): (Coin<T>, Coin<T>) {
    // Validate balance
    let amount_available = coin::value(&coin);
    assert!(amount_available >= amount_required, errors::invalid_amount());

    // Split deposit and refund
    if (amount_required == 0) {
        (coin::zero<T>(ctx), coin)
    } else if (amount_required == amount_available) {
        (coin, coin::zero<T>(ctx))
    } else {
        let deposit_coin = coin::split(&mut coin, amount_required, ctx);
        (deposit_coin, coin)
    }
}

/// Transfer a non-zero coin, or destroy it when it is an empty placeholder.
fun transfer_or_destroy_zero<T>(coin: Coin<T>, recipient: address) {
    // Transfer or destroy
    if (coin::value(&coin) > 0) {
        transfer::public_transfer(coin, recipient);
    } else {
        coin::destroy_zero(coin);
    }
}
