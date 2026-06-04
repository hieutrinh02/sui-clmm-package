module sui_clmm_package::tick;

use sui::table::{Self, Table};
use sui_clmm_package::errors;
use sui_clmm_package::signed_math::{Self, I128};

/// Per-tick accounting. liquidity_net is applied when swap crosses the tick.
public struct TickInfo has store, drop {
    liquidity_gross: u128,
    liquidity_net: I128,
    fee_growth_outside_x_x128: u256,
    fee_growth_outside_y_x128: u256,
    initialized: bool,
}

/// Create an empty tick table.
public(package) fun new(ctx: &mut TxContext): Table<u32, TickInfo> {
    table::new<u32, TickInfo>(ctx)
}

/// Update a tick and return whether it flipped initialized state.
public(package) fun update(
    ticks: &mut Table<u32, TickInfo>,
    tick: u32,
    current_tick: u32,
    liquidity_delta: I128,
    fee_growth_global_x_x128: u256,
    fee_growth_global_y_x128: u256,
    upper: bool,
    max_liquidity: u128,
): bool {
    // Ensure tick info exists
    if (!table::contains(ticks, tick)) {
        table::add(ticks, tick, TickInfo {
            liquidity_gross: 0,
            liquidity_net: signed_math::zero_i128(),
            fee_growth_outside_x_x128: 0,
            fee_growth_outside_y_x128: 0,
            initialized: false,
        });
    };

    // Compute gross liquidity after delta
    let tick_info = table::borrow_mut(ticks, tick);
    let liquidity_gross_before = tick_info.liquidity_gross;
    let liquidity_gross_after =
        signed_math::add_delta_u128(liquidity_gross_before, liquidity_delta, errors::invalid_liquidity());
    assert!(
        liquidity_gross_after <= max_liquidity,
        errors::max_liquidity_per_tick_exceeded(),
    );
    let flipped = (liquidity_gross_after == 0) != (liquidity_gross_before == 0);

    // Initialize tick if it is newly receiving liquidity.
    if (liquidity_gross_before == 0) {
        if (tick <= current_tick) {
            tick_info.fee_growth_outside_x_x128 = fee_growth_global_x_x128;
            tick_info.fee_growth_outside_y_x128 = fee_growth_global_y_x128;
        };
        tick_info.initialized = true;
    };

    // Update tick liquidity
    tick_info.liquidity_gross = liquidity_gross_after;
    tick_info.liquidity_net = if (upper) {
        signed_math::sub_i128(tick_info.liquidity_net, liquidity_delta)
    } else {
        signed_math::add_i128(tick_info.liquidity_net, liquidity_delta)
    };

    flipped
}

/// Return fee growth inside a tick range.
public(package) fun get_fee_growth_inside(
    ticks: &Table<u32, TickInfo>,
    tick_lower: u32,
    tick_upper: u32,
    current_tick: u32,
    fee_growth_global_x_x128: u256,
    fee_growth_global_y_x128: u256,
): (u256, u256) {
    // Read tick accumulators
    let lower = table::borrow(ticks, tick_lower);
    let upper = table::borrow(ticks, tick_upper);

    // Compute fee growth below range
    let (fee_growth_below_x_x128, fee_growth_below_y_x128) = if (current_tick >= tick_lower) {
        (lower.fee_growth_outside_x_x128, lower.fee_growth_outside_y_x128)
    } else {
        (
            fee_growth_global_x_x128 - lower.fee_growth_outside_x_x128,
            fee_growth_global_y_x128 - lower.fee_growth_outside_y_x128,
        )
    };

    // Compute fee growth above range
    let (fee_growth_above_x_x128, fee_growth_above_y_x128) = if (current_tick < tick_upper) {
        (upper.fee_growth_outside_x_x128, upper.fee_growth_outside_y_x128)
    } else {
        (
            fee_growth_global_x_x128 - upper.fee_growth_outside_x_x128,
            fee_growth_global_y_x128 - upper.fee_growth_outside_y_x128,
        )
    };

    // Return fee growth inside range
    (
        fee_growth_global_x_x128 - fee_growth_below_x_x128 - fee_growth_above_x_x128,
        fee_growth_global_y_x128 - fee_growth_below_y_x128 - fee_growth_above_y_x128,
    )
}

/// Cross a tick, flip outside fee accumulators, and return liquidity net.
public(package) fun cross(
    ticks: &mut Table<u32, TickInfo>,
    tick: u32,
    fee_growth_global_x_x128: u256,
    fee_growth_global_y_x128: u256,
): I128 {
    // Flip outside accumulators
    let tick_info = table::borrow_mut(ticks, tick);
    tick_info.fee_growth_outside_x_x128 =
        fee_growth_global_x_x128 - tick_info.fee_growth_outside_x_x128;
    tick_info.fee_growth_outside_y_x128 =
        fee_growth_global_y_x128 - tick_info.fee_growth_outside_y_x128;

    // Return liquidity net
    tick_info.liquidity_net
}

/// Remove empty tick data.
public(package) fun clear(ticks: &mut Table<u32, TickInfo>, tick: u32) {
    let tick_info = table::remove(ticks, tick);
    assert!(tick_info.liquidity_gross == 0, errors::invalid_liquidity());
}

/// Return tick gross liquidity.
public(package) fun liquidity_gross(ticks: &Table<u32, TickInfo>, tick: u32): u128 {
    table::borrow(ticks, tick).liquidity_gross
}

/// Return tick net liquidity.
public(package) fun liquidity_net(ticks: &Table<u32, TickInfo>, tick: u32): I128 {
    table::borrow(ticks, tick).liquidity_net
}

/// Return tick outside fee growth accumulators.
public(package) fun fee_growth_outside(
    ticks: &Table<u32, TickInfo>,
    tick: u32,
): (u256, u256) {
    let tick_info = table::borrow(ticks, tick);
    (
        tick_info.fee_growth_outside_x_x128,
        tick_info.fee_growth_outside_y_x128,
    )
}

/// Return true if tick info is initialized.
public(package) fun initialized(ticks: &Table<u32, TickInfo>, tick: u32): bool {
    table::borrow(ticks, tick).initialized
}
