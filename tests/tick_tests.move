#[test_only]
module sui_clmm_package::tick_tests;

use sui::table;
use sui::test_scenario;
use sui_clmm_package::signed_math;
use sui_clmm_package::tick;

#[test]
fun test_update_lower_happy_path() {
    // Setup
    let mut scenario = test_scenario::begin(@0xA11CE);
    let mut ticks = tick::new(scenario.ctx());

    // Interact
    let flipped_on = tick::update(
        &mut ticks,
        100,
        150,
        signed_math::new_i128(10, false),
        1000,
        2000,
        false,
        100,
    );
    let flipped_still_on = tick::update(
        &mut ticks,
        100,
        150,
        signed_math::new_i128(5, false),
        3000,
        4000,
        false,
        100,
    );
    let liquidity_net = tick::liquidity_net(&ticks, 100);
    let (fee_growth_outside_x, fee_growth_outside_y) = tick::fee_growth_outside(&ticks, 100);
    let contains_before_clear = table::contains(&ticks, 100);
    let initialized_before_clear = tick::initialized(&ticks, 100);
    let liquidity_gross_before_clear = tick::liquidity_gross(&ticks, 100);
    let liquidity_net_before_clear = liquidity_net;
    let flipped_off = tick::update(
        &mut ticks,
        100,
        150,
        signed_math::new_i128(15, true),
        3000,
        4000,
        false,
        100,
    );
    let liquidity_net = tick::liquidity_net(&ticks, 100);
    let liquidity_gross_after_remove = tick::liquidity_gross(&ticks, 100);
    let liquidity_net_after_remove = liquidity_net;
    tick::clear(&mut ticks, 100);
    let contains_after_clear = table::contains(&ticks, 100);
    scenario.end();

    // Assert
    assert!(flipped_on);
    assert!(!flipped_still_on);
    assert!(flipped_off);
    assert!(contains_before_clear);
    assert!(initialized_before_clear);
    assert!(liquidity_gross_before_clear == 15);
    assert!(signed_math::value_i128(liquidity_net_before_clear) == 15);
    assert!(!signed_math::is_negative_i128(liquidity_net_before_clear));
    assert!(liquidity_gross_after_remove == 0);
    assert!(signed_math::value_i128(liquidity_net_after_remove) == 0);
    assert!(!signed_math::is_negative_i128(liquidity_net_after_remove));
    assert!(fee_growth_outside_x == 1000);
    assert!(fee_growth_outside_y == 2000);
    assert!(!contains_after_clear);
    table::destroy_empty(ticks);
}

#[test]
fun test_update_upper_happy_path() {
    // Setup
    let mut scenario = test_scenario::begin(@0xA11CE);
    let mut ticks = tick::new(scenario.ctx());

    // Interact
    let flipped_on = tick::update(
        &mut ticks,
        200,
        150,
        signed_math::new_i128(10, false),
        1000,
        2000,
        true,
        100,
    );
    let liquidity_net = tick::liquidity_net(&ticks, 200);
    let (fee_growth_outside_x, fee_growth_outside_y) = tick::fee_growth_outside(&ticks, 200);
    let contains_before_clear = table::contains(&ticks, 200);
    let initialized_before_clear = tick::initialized(&ticks, 200);
    let liquidity_gross_before_clear = tick::liquidity_gross(&ticks, 200);
    let liquidity_net_before_clear = liquidity_net;
    let flipped_off = tick::update(
        &mut ticks,
        200,
        150,
        signed_math::new_i128(10, true),
        1000,
        2000,
        true,
        100,
    );
    let liquidity_net = tick::liquidity_net(&ticks, 200);
    let liquidity_gross_after_remove = tick::liquidity_gross(&ticks, 200);
    let liquidity_net_after_remove = liquidity_net;
    tick::clear(&mut ticks, 200);
    let contains_after_clear = table::contains(&ticks, 200);
    scenario.end();

    // Assert
    assert!(flipped_on);
    assert!(flipped_off);
    assert!(contains_before_clear);
    assert!(initialized_before_clear);
    assert!(liquidity_gross_before_clear == 10);
    assert!(signed_math::value_i128(liquidity_net_before_clear) == 10);
    assert!(signed_math::is_negative_i128(liquidity_net_before_clear));
    assert!(liquidity_gross_after_remove == 0);
    assert!(signed_math::value_i128(liquidity_net_after_remove) == 0);
    assert!(!signed_math::is_negative_i128(liquidity_net_after_remove));
    assert!(fee_growth_outside_x == 0);
    assert!(fee_growth_outside_y == 0);
    assert!(!contains_after_clear);
    table::destroy_empty(ticks);
}

#[test, expected_failure(abort_code = 4, location = sui_clmm_package::signed_math)]
fun test_update_revert_liquidity_underflow() {
    // Setup
    let mut scenario = test_scenario::begin(@0xA11CE);
    let mut ticks = tick::new(scenario.ctx());

    // Interact
    tick::update(
        &mut ticks,
        100,
        150,
        signed_math::new_i128(1, true),
        0,
        0,
        false,
        100,
    );
    table::drop(ticks);
    scenario.end();
}

#[test, expected_failure(abort_code = 9, location = sui_clmm_package::tick)]
fun test_update_revert_max_liquidity() {
    // Setup
    let mut scenario = test_scenario::begin(@0xA11CE);
    let mut ticks = tick::new(scenario.ctx());

    // Interact
    tick::update(
        &mut ticks,
        100,
        150,
        signed_math::new_i128(101, false),
        0,
        0,
        false,
        100,
    );
    table::drop(ticks);
    scenario.end();
}

#[test]
fun test_get_fee_growth_inside_happy_path() {
    // Setup
    let mut scenario = test_scenario::begin(@0xA11CE);
    let mut ticks = tick::new(scenario.ctx());
    tick::update(
        &mut ticks,
        100,
        150,
        signed_math::new_i128(10, false),
        10,
        20,
        false,
        100,
    );
    tick::update(
        &mut ticks,
        200,
        150,
        signed_math::new_i128(10, false),
        10,
        20,
        true,
        100,
    );

    // Interact
    let (inside_x, inside_y) = tick::get_fee_growth_inside(&ticks, 100, 200, 150, 100, 200);
    tick::update(&mut ticks, 100, 150, signed_math::new_i128(10, true), 100, 200, false, 100);
    tick::update(&mut ticks, 200, 150, signed_math::new_i128(10, true), 100, 200, true, 100);
    tick::clear(&mut ticks, 100);
    tick::clear(&mut ticks, 200);
    let contains_lower_after_clear = table::contains(&ticks, 100);
    let contains_upper_after_clear = table::contains(&ticks, 200);
    scenario.end();

    // Assert
    assert!(inside_x == 90);
    assert!(inside_y == 180);
    assert!(!contains_lower_after_clear);
    assert!(!contains_upper_after_clear);
    table::destroy_empty(ticks);
}

#[test]
fun test_get_fee_growth_inside_below_range_happy_path() {
    // Setup
    let mut scenario = test_scenario::begin(@0xA11CE);
    let mut ticks = tick::new(scenario.ctx());
    tick::update(
        &mut ticks,
        100,
        50,
        signed_math::new_i128(10, false),
        0,
        0,
        false,
        100,
    );
    tick::update(
        &mut ticks,
        200,
        50,
        signed_math::new_i128(10, false),
        0,
        0,
        true,
        100,
    );

    // Interact
    let (inside_x, inside_y) = tick::get_fee_growth_inside(&ticks, 100, 200, 50, 100, 200);
    tick::update(&mut ticks, 100, 50, signed_math::new_i128(10, true), 100, 200, false, 100);
    tick::update(&mut ticks, 200, 50, signed_math::new_i128(10, true), 100, 200, true, 100);
    tick::clear(&mut ticks, 100);
    tick::clear(&mut ticks, 200);
    let contains_lower_after_clear = table::contains(&ticks, 100);
    let contains_upper_after_clear = table::contains(&ticks, 200);
    scenario.end();

    // Assert
    assert!(inside_x == 0);
    assert!(inside_y == 0);
    assert!(!contains_lower_after_clear);
    assert!(!contains_upper_after_clear);
    table::destroy_empty(ticks);
}

#[test]
fun test_get_fee_growth_inside_above_range_happy_path() {
    // Setup
    let mut scenario = test_scenario::begin(@0xA11CE);
    let mut ticks = tick::new(scenario.ctx());
    tick::update(
        &mut ticks,
        100,
        250,
        signed_math::new_i128(10, false),
        10,
        20,
        false,
        100,
    );
    tick::update(
        &mut ticks,
        200,
        250,
        signed_math::new_i128(10, false),
        30,
        50,
        true,
        100,
    );

    // Interact
    let (inside_x, inside_y) = tick::get_fee_growth_inside(&ticks, 100, 200, 250, 100, 200);
    tick::update(&mut ticks, 100, 250, signed_math::new_i128(10, true), 100, 200, false, 100);
    tick::update(&mut ticks, 200, 250, signed_math::new_i128(10, true), 100, 200, true, 100);
    tick::clear(&mut ticks, 100);
    tick::clear(&mut ticks, 200);
    let contains_lower_after_clear = table::contains(&ticks, 100);
    let contains_upper_after_clear = table::contains(&ticks, 200);
    scenario.end();

    // Assert
    assert!(inside_x == 20);
    assert!(inside_y == 30);
    assert!(!contains_lower_after_clear);
    assert!(!contains_upper_after_clear);
    table::destroy_empty(ticks);
}

#[test, expected_failure(abort_code = sui::dynamic_field::EFieldDoesNotExist)]
fun test_get_fee_growth_inside_revert_missing_tick() {
    // Setup
    let mut scenario = test_scenario::begin(@0xA11CE);
    let ticks = tick::new(scenario.ctx());

    // Interact
    tick::get_fee_growth_inside(&ticks, 100, 200, 150, 100, 200);
    table::drop(ticks);
    scenario.end();
}

#[test]
fun test_cross_happy_path() {
    // Setup
    let mut scenario = test_scenario::begin(@0xA11CE);
    let mut ticks = tick::new(scenario.ctx());
    tick::update(
        &mut ticks,
        100,
        150,
        signed_math::new_i128(10, false),
        10,
        20,
        false,
        100,
    );

    // Interact
    let liquidity_net = tick::cross(&mut ticks, 100, 100, 200);
    let (fee_growth_outside_x, fee_growth_outside_y) = tick::fee_growth_outside(&ticks, 100);
    tick::update(&mut ticks, 100, 150, signed_math::new_i128(10, true), 100, 200, false, 100);
    tick::clear(&mut ticks, 100);
    let contains_after_clear = table::contains(&ticks, 100);
    scenario.end();

    // Assert
    assert!(signed_math::value_i128(liquidity_net) == 10);
    assert!(!signed_math::is_negative_i128(liquidity_net));
    assert!(fee_growth_outside_x == 90);
    assert!(fee_growth_outside_y == 180);
    assert!(!contains_after_clear);
    table::destroy_empty(ticks);
}

#[test, expected_failure(abort_code = sui::dynamic_field::EFieldDoesNotExist)]
fun test_cross_revert_missing_tick() {
    // Setup
    let mut scenario = test_scenario::begin(@0xA11CE);
    let mut ticks = tick::new(scenario.ctx());

    // Interact
    tick::cross(&mut ticks, 100, 100, 200);
    table::drop(ticks);
    scenario.end();
}

#[test]
fun test_clear_happy_path() {
    // Setup
    let mut scenario = test_scenario::begin(@0xA11CE);
    let mut ticks = tick::new(scenario.ctx());
    tick::update(&mut ticks, 100, 150, signed_math::new_i128(1, false), 0, 0, false, 100);
    tick::update(&mut ticks, 100, 150, signed_math::new_i128(1, true), 0, 0, false, 100);

    // Interact
    tick::clear(&mut ticks, 100);
    let contains_after_clear = table::contains(&ticks, 100);
    scenario.end();

    // Assert
    assert!(!contains_after_clear);
    table::destroy_empty(ticks);
}

#[test, expected_failure(abort_code = 4, location = sui_clmm_package::tick)]
fun test_clear_revert_non_empty_tick() {
    // Setup
    let mut scenario = test_scenario::begin(@0xA11CE);
    let mut ticks = tick::new(scenario.ctx());
    tick::update(&mut ticks, 100, 150, signed_math::new_i128(1, false), 0, 0, false, 100);

    // Interact
    tick::clear(&mut ticks, 100);
    table::drop(ticks);
    scenario.end();
}
