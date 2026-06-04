module sui_clmm_package::position;

use sui_clmm_package::errors;
use sui_clmm_package::signed_math::{Self, I128};

// User owned position
public struct Position<phantom X, phantom Y> has key, store {
    id: UID,
    pool_id: ID,
    tick_lower: u32,
    tick_upper: u32,
    liquidity: u128,
    fee_growth_inside_x_last_x128: u256,
    fee_growth_inside_y_last_x128: u256,
    tokens_owed_x: u64,
    tokens_owed_y: u64,
}

/// Create a Position object with zero liquidity for the caller to initialize.
public(package) fun mint<X, Y>(
    pool_id: ID,
    tick_lower: u32,
    tick_upper: u32,
    ctx: &mut TxContext,
): Position<X, Y> {
    Position<X, Y> {
        id: object::new(ctx),
        pool_id,
        tick_lower,
        tick_upper,
        liquidity: 0,
        fee_growth_inside_x_last_x128: 0,
        fee_growth_inside_y_last_x128: 0,
        tokens_owed_x: 0,
        tokens_owed_y: 0,
    }
}

/// Update position fees, liquidity, and fee checkpoints.
public(package) fun update<X, Y>(
    position: &mut Position<X, Y>,
    liquidity_delta: I128,
    fee_growth_inside_x_x128: u256,
    fee_growth_inside_y_x128: u256,
) {
    // Compute next liquidity
    let liquidity_before = position.liquidity;
    let liquidity_next = if (signed_math::value_i128(liquidity_delta) == 0) {
        assert!(liquidity_before > 0, errors::invalid_liquidity());
        liquidity_before
    } else {
        signed_math::add_delta_u128(liquidity_before, liquidity_delta, errors::invalid_liquidity())
    };

    // Accrue fees earned.
    let fee_growth_inside_x_delta =
        fee_growth_inside_x_x128 - position.fee_growth_inside_x_last_x128;
    let fee_growth_inside_y_delta =
        fee_growth_inside_y_x128 - position.fee_growth_inside_y_last_x128;
    let fee_owed_x = (((liquidity_before as u256) * fee_growth_inside_x_delta) >> 128) as u64;
    let fee_owed_y = (((liquidity_before as u256) * fee_growth_inside_y_delta) >> 128) as u64;

    // Update liquidity.
    if (signed_math::value_i128(liquidity_delta) != 0) {
        position.liquidity = liquidity_next;
    };

    // Update fee checkpoints.
    position.fee_growth_inside_x_last_x128 = fee_growth_inside_x_x128;
    position.fee_growth_inside_y_last_x128 = fee_growth_inside_y_x128;

    // Credit fees.
    if (fee_owed_x > 0 || fee_owed_y > 0) {
        position.tokens_owed_x = position.tokens_owed_x + fee_owed_x;
        position.tokens_owed_y = position.tokens_owed_y + fee_owed_y;
    };
}

/// Credit owed principal amounts to a Position.
public(package) fun credit_owed<X, Y>(position: &mut Position<X, Y>, amount_x: u64, amount_y: u64) {
    // Update owed balances
    position.tokens_owed_x = position.tokens_owed_x + amount_x;
    position.tokens_owed_y = position.tokens_owed_y + amount_y;
}

/// Remove collectible owed tokens from a Position.
public(package) fun collect<X, Y>(
    position: &mut Position<X, Y>,
    amount_x_requested: u64,
    amount_y_requested: u64,
): (u64, u64) {
    // Compute collected amounts
    let amount_x = if (amount_x_requested < position.tokens_owed_x) {
        amount_x_requested
    } else {
        position.tokens_owed_x
    };
    let amount_y = if (amount_y_requested < position.tokens_owed_y) {
        amount_y_requested
    } else {
        position.tokens_owed_y
    };

    // Update owed balances
    position.tokens_owed_x = position.tokens_owed_x - amount_x;
    position.tokens_owed_y = position.tokens_owed_y - amount_y;

    // Return collected amounts
    (amount_x, amount_y)
}

/// Destroy an empty Position object after all liquidity and owed tokens are gone.
public(package) fun burn_empty<X, Y>(position: Position<X, Y>) {
    // Unpack position
    let Position {
        id,
        pool_id: _,
        tick_lower: _,
        tick_upper: _,
        liquidity,
        fee_growth_inside_x_last_x128: _,
        fee_growth_inside_y_last_x128: _,
        tokens_owed_x,
        tokens_owed_y,
    } = position;

    // Validate empty state
    assert!(liquidity == 0, errors::invalid_liquidity());
    assert!(tokens_owed_x == 0 && tokens_owed_y == 0, errors::invalid_amount());

    // Delete object ID
    object::delete(id);
}

/// Return the position object ID.
public fun id<X, Y>(position: &Position<X, Y>): ID {
    object::id(position)
}

/// Return the pool ID this position belongs to.
public fun pool_id<X, Y>(position: &Position<X, Y>): ID {
    position.pool_id
}

/// Return the position lower tick.
public fun tick_lower<X, Y>(position: &Position<X, Y>): u32 {
    position.tick_lower
}

/// Return the position upper tick.
public fun tick_upper<X, Y>(position: &Position<X, Y>): u32 {
    position.tick_upper
}

/// Return the position liquidity.
public fun liquidity<X, Y>(position: &Position<X, Y>): u128 {
    position.liquidity
}

/// Return token X owed to the position.
public fun tokens_owed_x<X, Y>(position: &Position<X, Y>): u64 {
    position.tokens_owed_x
}

/// Return token Y owed to the position.
public fun tokens_owed_y<X, Y>(position: &Position<X, Y>): u64 {
    position.tokens_owed_y
}
