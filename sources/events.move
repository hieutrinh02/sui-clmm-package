module sui_clmm_package::events;

use sui::event;

public struct FactoryCreated has copy, drop {
    factory_id: ID,
    admin: address,
    default_fee_bps: u64,
    default_tick_spacing: u32,
}

public struct PoolCreated<phantom X, phantom Y> has copy, drop {
    factory_id: ID,
    pool_id: ID,
    admin: address,
    fee_bps: u64,
    tick_spacing: u32,
    sqrt_price_x64: u128,
    current_tick: u32,
    pool_count: u64,
}

public struct PositionMinted<phantom X, phantom Y> has copy, drop {
    pool_id: ID,
    position_id: ID,
    owner: address,
    tick_lower: u32,
    tick_upper: u32,
    liquidity: u128,
    amount_x: u64,
    amount_y: u64,
}

public struct PositionModified<phantom X, phantom Y> has copy, drop {
    pool_id: ID,
    position_id: ID,
    liquidity_delta: u128,
    liquidity_delta_negative: bool,
    amount_x: u64,
    amount_y: u64,
}

public struct Swap<phantom X, phantom Y> has copy, drop {
    pool_id: ID,
    sender: address,
    zero_for_one: bool,
    amount_in: u64,
    amount_out: u64,
    fee_amount: u64,
    sqrt_price_x64: u128,
    liquidity: u128,
    tick: u32,
}

public struct Collect<phantom X, phantom Y> has copy, drop {
    pool_id: ID,
    position_id: ID,
    recipient: address,
    amount_x: u64,
    amount_y: u64,
}

/// Emit factory initialization data.
public(package) fun emit_factory_created(
    factory_id: ID,
    admin: address,
    default_fee_bps: u64,
    default_tick_spacing: u32,
) {
    event::emit(FactoryCreated {
        factory_id,
        admin,
        default_fee_bps,
        default_tick_spacing,
    });
}

/// Emit pool creation data.
public(package) fun emit_pool_created<X, Y>(
    factory_id: ID,
    pool_id: ID,
    admin: address,
    fee_bps: u64,
    tick_spacing: u32,
    sqrt_price_x64: u128,
    current_tick: u32,
    pool_count: u64,
) {
    event::emit(PoolCreated<X, Y> {
        factory_id,
        pool_id,
        admin,
        fee_bps,
        tick_spacing,
        sqrt_price_x64,
        current_tick,
        pool_count,
    });
}

/// Emit position mint details.
public(package) fun emit_position_minted<X, Y>(
    pool_id: ID,
    position_id: ID,
    owner: address,
    tick_lower: u32,
    tick_upper: u32,
    liquidity: u128,
    amount_x: u64,
    amount_y: u64,
) {
    event::emit(PositionMinted<X, Y> {
        pool_id,
        position_id,
        owner,
        tick_lower,
        tick_upper,
        liquidity,
        amount_x,
        amount_y,
    });
}

/// Emit position liquidity modification details.
public(package) fun emit_position_modified<X, Y>(
    pool_id: ID,
    position_id: ID,
    liquidity_delta: u128,
    liquidity_delta_negative: bool,
    amount_x: u64,
    amount_y: u64,
) {
    event::emit(PositionModified<X, Y> {
        pool_id,
        position_id,
        liquidity_delta,
        liquidity_delta_negative,
        amount_x,
        amount_y,
    });
}

/// Emit a completed swap.
public(package) fun emit_swap<X, Y>(
    pool_id: ID,
    sender: address,
    zero_for_one: bool,
    amount_in: u64,
    amount_out: u64,
    fee_amount: u64,
    sqrt_price_x64: u128,
    liquidity: u128,
    tick: u32,
) {
    event::emit(Swap<X, Y> {
        pool_id,
        sender,
        zero_for_one,
        amount_in,
        amount_out,
        fee_amount,
        sqrt_price_x64,
        liquidity,
        tick,
    });
}

/// Emit collected position tokens.
public(package) fun emit_collect<X, Y>(
    pool_id: ID,
    position_id: ID,
    recipient: address,
    amount_x: u64,
    amount_y: u64,
) {
    event::emit(Collect<X, Y> {
        pool_id,
        position_id,
        recipient,
        amount_x,
        amount_y,
    });
}
