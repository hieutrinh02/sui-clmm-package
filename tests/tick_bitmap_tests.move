#[test_only]
module sui_clmm_package::tick_bitmap_tests;

use sui::table;
use sui::test_scenario;
use sui_clmm_package::constants;
use sui_clmm_package::signed_math;
use sui_clmm_package::tick_bitmap;
use sui_clmm_package::tick_math;

#[test]
fun test_new_happy_path() {
    // Setup
    let mut scenario = test_scenario::begin(@0xA11CE);
    let bitmap = tick_bitmap::new(scenario.ctx());

    // Interact
    let (has_below, below) = tick_bitmap::next_below(
        &bitmap,
        tick_math::offset(),
        constants::default_tick_spacing(),
    );
    let (has_above, above) = tick_bitmap::next_above(
        &bitmap,
        tick_math::offset(),
        constants::default_tick_spacing(),
    );
    let length = table::length(&bitmap);
    scenario.end();
    table::destroy_empty(bitmap);

    // Assert
    assert!(!has_below);
    assert!(below == 0);
    assert!(!has_above);
    assert!(above == 0);
    assert!(length == 0);
}

#[test]
fun test_flip_tick_happy_path() {
    // Setup
    let mut scenario = test_scenario::begin(@0xA11CE);
    let mut bitmap = tick_bitmap::new(scenario.ctx());
    let upper = tick_math::encode_tick(signed_math::new_i32(60, false));

    // Interact
    tick_bitmap::flip_tick(&mut bitmap, upper, constants::default_tick_spacing());
    let (has_after_on, tick_after_on) = tick_bitmap::next_above(
        &bitmap,
        tick_math::offset(),
        constants::default_tick_spacing(),
    );
    let length_after_on = table::length(&bitmap);
    tick_bitmap::flip_tick(&mut bitmap, upper, constants::default_tick_spacing());
    let (has_after_off, tick_after_off) = tick_bitmap::next_above(
        &bitmap,
        tick_math::offset(),
        constants::default_tick_spacing(),
    );
    let length_after_off = table::length(&bitmap);
    scenario.end();
    table::drop(bitmap);

    // Assert
    assert!(has_after_on);
    assert!(tick_after_on == upper);
    assert!(length_after_on == 1);
    assert!(!has_after_off);
    assert!(tick_after_off == 0);
    assert!(length_after_off == 1);
}

#[test, expected_failure(arithmetic_error, location = sui_clmm_package::tick_bitmap)]
fun test_flip_tick_revert_zero_spacing() {
    // Setup
    let mut scenario = test_scenario::begin(@0xA11CE);
    let mut bitmap = tick_bitmap::new(scenario.ctx());

    // Interact
    tick_bitmap::flip_tick(&mut bitmap, tick_math::offset(), 0);
    table::drop(bitmap);
    scenario.end();
}

#[test]
fun test_next_below_happy_path() {
    // Setup
    let mut scenario = test_scenario::begin(@0xA11CE);
    let mut bitmap = tick_bitmap::new(scenario.ctx());
    let far_lower = tick_math::encode_tick(signed_math::new_i32(120, true));
    let near_lower = tick_math::encode_tick(signed_math::new_i32(60, true));

    // Interact
    tick_bitmap::flip_tick(&mut bitmap, far_lower, constants::default_tick_spacing());
    tick_bitmap::flip_tick(&mut bitmap, near_lower, constants::default_tick_spacing());
    let (has_below, below) = tick_bitmap::next_below(
        &bitmap,
        tick_math::offset(),
        constants::default_tick_spacing(),
    );
    scenario.end();
    table::drop(bitmap);

    // Assert
    assert!(has_below);
    assert!(below == near_lower);
}

#[test, expected_failure(arithmetic_error, location = sui_clmm_package::tick_bitmap)]
fun test_next_below_revert_zero_spacing() {
    // Setup
    let mut scenario = test_scenario::begin(@0xA11CE);
    let bitmap = tick_bitmap::new(scenario.ctx());

    // Interact
    tick_bitmap::next_below(&bitmap, tick_math::offset(), 0);
    table::drop(bitmap);
    scenario.end();
}

#[test]
fun test_next_above_happy_path() {
    // Setup
    let mut scenario = test_scenario::begin(@0xA11CE);
    let mut bitmap = tick_bitmap::new(scenario.ctx());
    let near_upper = tick_math::encode_tick(signed_math::new_i32(60, false));
    let far_upper = tick_math::encode_tick(signed_math::new_i32(120, false));

    // Interact
    tick_bitmap::flip_tick(&mut bitmap, near_upper, constants::default_tick_spacing());
    tick_bitmap::flip_tick(&mut bitmap, far_upper, constants::default_tick_spacing());
    let (has_above, above) = tick_bitmap::next_above(
        &bitmap,
        tick_math::offset(),
        constants::default_tick_spacing(),
    );
    scenario.end();
    table::drop(bitmap);

    // Assert
    assert!(has_above);
    assert!(above == near_upper);
}

#[test, expected_failure(arithmetic_error, location = sui_clmm_package::tick_bitmap)]
fun test_next_above_revert_zero_spacing() {
    // Setup
    let mut scenario = test_scenario::begin(@0xA11CE);
    let bitmap = tick_bitmap::new(scenario.ctx());

    // Interact
    tick_bitmap::next_above(&bitmap, tick_math::offset(), 0);
    table::drop(bitmap);
    scenario.end();
}
