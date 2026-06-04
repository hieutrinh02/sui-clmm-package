module sui_clmm_package::factory;

use std::ascii;
use std::type_name::{Self, TypeName};
use sui::table::{Self, Table};
use sui_clmm_package::constants;
use sui_clmm_package::errors;
use sui_clmm_package::events;
use sui_clmm_package::pool;

/// Shared protocol config.
public struct Factory has key {
    id: UID,
    default_fee_bps: u64,
    default_tick_spacing: u32,
    default_max_liquidity_per_tick: u128,
    pools: Table<PoolKey, ID>,
    pool_count: u64,
}

/// Capability-gated admin authority. Whoever owns this object can create new pools through the shared factory.
public struct AdminCap has key, store {
    id: UID,
}

/// Pool registry key for a canonical coin pair.
public struct PoolKey has copy, drop, store {
    coin_a: TypeName,
    coin_b: TypeName,
}

/// Package initializer. Creates the shared Factory and transfers AdminCap to the publisher.
fun init(ctx: &mut TxContext) {
    // Get sender
    let sender = ctx.sender();

    // Create factory
    let factory = Factory {
        id: object::new(ctx),
        default_fee_bps: constants::default_fee_bps(),
        default_tick_spacing: constants::default_tick_spacing(),
        default_max_liquidity_per_tick: constants::default_max_liquidity_per_tick(),
        pools: table::new<PoolKey, ID>(ctx),
        pool_count: 0,
    };
    let factory_id = object::id(&factory);

    // Create admin cap
    let cap = AdminCap {
        id: object::new(ctx),
    };

    // Emit event
    events::emit_factory_created(
        factory_id,
        sender,
        constants::default_fee_bps(),
        constants::default_tick_spacing(),
    );

    // Transfer objects
    transfer::share_object(factory);
    transfer::transfer(cap, sender);
}

/// Create a new shared CLMM pool for pair X/Y. Requires AdminCap ownership.
entry fun create_pool<X, Y>(
    factory: &mut Factory,
    _cap: &AdminCap,
    sqrt_price_x64: u128,
    ctx: &mut TxContext,
) {
    // Create pool key
    let pool_key = pool_key<X, Y>();

    // Check pool
    assert!(!table::contains(&factory.pools, pool_key), errors::pool_already_exists());

    // Create pool
    let (pool_id, current_tick) = pool::new<X, Y>(
        factory.default_fee_bps,
        factory.default_tick_spacing,
        factory.default_max_liquidity_per_tick,
        sqrt_price_x64,
        ctx,
    );

    // Register pool
    table::add(&mut factory.pools, pool_key, pool_id);

    // Update counter
    factory.pool_count = factory.pool_count + 1;

    // Emit event
    events::emit_pool_created<X, Y>(
        object::id(factory),
        pool_id,
        ctx.sender(),
        factory.default_fee_bps,
        factory.default_tick_spacing,
        sqrt_price_x64,
        current_tick,
        factory.pool_count,
    );
}

/// Return the factory object ID.
public fun id(factory: &Factory): ID {
    object::id(factory)
}

/// Return the number of pools created by this factory.
public fun pool_count(factory: &Factory): u64 {
    factory.pool_count
}

/// Return the default swap fee in basis points.
public fun default_fee_bps(factory: &Factory): u64 {
    factory.default_fee_bps
}

/// Return the default tick spacing.
public fun default_tick_spacing(factory: &Factory): u32 {
    factory.default_tick_spacing
}

/// Return the default max liquidity allowed per initialized tick.
public fun default_max_liquidity_per_tick(factory: &Factory): u128 {
    factory.default_max_liquidity_per_tick
}

/// Return true if a pool exists for coin pair X/Y.
public fun has_pool<X, Y>(factory: &Factory): bool {
    // Create pool key
    let key = pool_key<X, Y>();

    // Check registry
    table::contains(&factory.pools, key)
}

/// Return the pool object ID for coin pair X/Y.
public fun pool_id<X, Y>(factory: &Factory): ID {
    // Create pool key
    let key = pool_key<X, Y>();

    // Read registry
    *table::borrow(&factory.pools, key)
}

/// Create a canonical pool key for coin pair X/Y.
fun pool_key<X, Y>(): PoolKey {
    // Get type names
    let coin_x = type_name::with_original_ids<X>();
    let coin_y = type_name::with_original_ids<Y>();

    // Validate pair
    assert!(!type_name_equal(&coin_x, &coin_y), errors::identical_coin_types());

    // Sort pair
    if (type_name_less(&coin_x, &coin_y)) {
        PoolKey { coin_a: coin_x, coin_b: coin_y }
    } else {
        PoolKey { coin_a: coin_y, coin_b: coin_x }
    }
}

/// Return true if two TypeName values have identical bytes.
fun type_name_equal(a: &TypeName, b: &TypeName): bool {
    // Read bytes
    let a_bytes = ascii::as_bytes(type_name::as_string(a));
    let b_bytes = ascii::as_bytes(type_name::as_string(b));

    // Read lengths
    let a_len = vector::length(a_bytes);
    let b_len = vector::length(b_bytes);

    // Compare lengths
    if (a_len != b_len) {
        return false
    };

    // Compare bytes
    let mut i = 0;
    while (i < a_len) {
        if (*vector::borrow(a_bytes, i) != *vector::borrow(b_bytes, i)) {
            return false
        };
        i = i + 1;
    };

    true
}

/// Return true if TypeName `a` sorts before TypeName `b`.
fun type_name_less(a: &TypeName, b: &TypeName): bool {
    // Read bytes
    let a_bytes = ascii::as_bytes(type_name::as_string(a));
    let b_bytes = ascii::as_bytes(type_name::as_string(b));

    // Read lengths
    let a_len = vector::length(a_bytes);
    let b_len = vector::length(b_bytes);
    let min_len = if (a_len < b_len) { a_len } else { b_len };

    // Compare shared prefix
    let mut i = 0;
    while (i < min_len) {
        let a_byte = *vector::borrow(a_bytes, i);
        let b_byte = *vector::borrow(b_bytes, i);
        if (a_byte < b_byte) {
            return true
        };
        if (a_byte > b_byte) {
            return false
        };
        i = i + 1;
    };

    // Compare lengths
    a_len < b_len
}
