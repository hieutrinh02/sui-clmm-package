#[test_only]
module sui_clmm_package::position_tests;

use sui::test_scenario;
use sui_clmm_package::position;
use sui_clmm_package::signed_math;

const Q128: u256 = 0x100000000000000000000000000000000;

public struct X {}
public struct Y {}

#[test]
fun test_mint_happy_path() {
    // Setup
    let mut scenario = test_scenario::begin(@0xA11CE);
    let pool_id = object::id_from_address(@0x123);

    // Interact
    let position = position::mint<X, Y>(pool_id, 10, 20, scenario.ctx());
    let position_id = position::id(&position);
    let position_pool_id = position::pool_id(&position);
    let tick_lower = position::tick_lower(&position);
    let tick_upper = position::tick_upper(&position);
    let liquidity = position::liquidity(&position);
    let tokens_owed_x = position::tokens_owed_x(&position);
    let tokens_owed_y = position::tokens_owed_y(&position);
    position::burn_empty(position);
    scenario.end();

    // Assert
    assert!(position_id != object::id_from_address(@0x0));
    assert!(position_pool_id == pool_id);
    assert!(tick_lower == 10);
    assert!(tick_upper == 20);
    assert!(liquidity == 0);
    assert!(tokens_owed_x == 0);
    assert!(tokens_owed_y == 0);
}

#[test]
fun test_update_happy_path() {
    // Setup
    let mut scenario = test_scenario::begin(@0xA11CE);
    let pool_id = object::id_from_address(@0x123);
    let mut position = position::mint<X, Y>(pool_id, 10, 20, scenario.ctx());

    // Interact
    position::update(&mut position, signed_math::new_i128(100, false), 0, 0);
    let liquidity_after_add = position::liquidity(&position);
    let tokens_owed_x_after_add = position::tokens_owed_x(&position);
    let tokens_owed_y_after_add = position::tokens_owed_y(&position);
    position::update(&mut position, signed_math::zero_i128(), Q128 * 3, Q128 * 5);
    let liquidity_after_poke = position::liquidity(&position);
    let tokens_owed_x_after_poke = position::tokens_owed_x(&position);
    let tokens_owed_y_after_poke = position::tokens_owed_y(&position);
    position::update(&mut position, signed_math::new_i128(40, true), Q128 * 4, Q128 * 7);
    let liquidity_after_remove = position::liquidity(&position);
    let tokens_owed_x_after_remove = position::tokens_owed_x(&position);
    let tokens_owed_y_after_remove = position::tokens_owed_y(&position);
    position::update(&mut position, signed_math::new_i128(60, true), Q128 * 4, Q128 * 7);
    position::collect(&mut position, 400, 700);
    position::burn_empty(position);
    scenario.end();

    // Assert
    assert!(liquidity_after_add == 100);
    assert!(tokens_owed_x_after_add == 0);
    assert!(tokens_owed_y_after_add == 0);
    assert!(liquidity_after_poke == 100);
    assert!(tokens_owed_x_after_poke == 300);
    assert!(tokens_owed_y_after_poke == 500);
    assert!(liquidity_after_remove == 60);
    assert!(tokens_owed_x_after_remove == 400);
    assert!(tokens_owed_y_after_remove == 700);
}

#[test, expected_failure(abort_code = 4, location = sui_clmm_package::position)]
fun test_update_revert_zero_delta_without_liquidity() {
    // Setup
    let mut scenario = test_scenario::begin(@0xA11CE);
    let pool_id = object::id_from_address(@0x123);
    let mut position = position::mint<X, Y>(pool_id, 10, 20, scenario.ctx());

    // Interact
    position::update(&mut position, signed_math::zero_i128(), 0, 0);
    position::burn_empty(position);
    scenario.end();
}

#[test, expected_failure(abort_code = 4, location = sui_clmm_package::signed_math)]
fun test_update_revert_liquidity_underflow() {
    // Setup
    let mut scenario = test_scenario::begin(@0xA11CE);
    let pool_id = object::id_from_address(@0x123);
    let mut position = position::mint<X, Y>(pool_id, 10, 20, scenario.ctx());

    // Interact
    position::update(&mut position, signed_math::new_i128(1, true), 0, 0);
    position::burn_empty(position);
    scenario.end();
}

#[test]
fun test_credit_and_collect_happy_path() {
    // Setup
    let mut scenario = test_scenario::begin(@0xA11CE);
    let pool_id = object::id_from_address(@0x123);
    let mut position = position::mint<X, Y>(pool_id, 10, 20, scenario.ctx());

    // Interact
    position::credit_owed(&mut position, 100, 200);
    let tokens_owed_x_after_credit = position::tokens_owed_x(&position);
    let tokens_owed_y_after_credit = position::tokens_owed_y(&position);
    let (collected_x, collected_y) = position::collect(&mut position, 40, 250);
    let tokens_owed_x_after_partial_collect = position::tokens_owed_x(&position);
    let tokens_owed_y_after_partial_collect = position::tokens_owed_y(&position);
    let (remaining_x, remaining_y) = position::collect(&mut position, 60, 0);
    let tokens_owed_x_after_full_collect = position::tokens_owed_x(&position);
    let tokens_owed_y_after_full_collect = position::tokens_owed_y(&position);
    position::burn_empty(position);
    scenario.end();

    // Assert
    assert!(tokens_owed_x_after_credit == 100);
    assert!(tokens_owed_y_after_credit == 200);
    assert!(collected_x == 40);
    assert!(collected_y == 200);
    assert!(tokens_owed_x_after_partial_collect == 60);
    assert!(tokens_owed_y_after_partial_collect == 0);
    assert!(remaining_x == 60);
    assert!(remaining_y == 0);
    assert!(tokens_owed_x_after_full_collect == 0);
    assert!(tokens_owed_y_after_full_collect == 0);
}

#[test]
fun test_burn_empty_happy_path() {
    // Setup
    let mut scenario = test_scenario::begin(@0xA11CE);
    let pool_id = object::id_from_address(@0x123);

    // Interact
    let position = position::mint<X, Y>(pool_id, 10, 20, scenario.ctx());
    let liquidity = position::liquidity(&position);
    let tokens_owed_x = position::tokens_owed_x(&position);
    let tokens_owed_y = position::tokens_owed_y(&position);
    position::burn_empty(position);
    scenario.end();

    // Assert
    assert!(liquidity == 0);
    assert!(tokens_owed_x == 0);
    assert!(tokens_owed_y == 0);
}

#[test, expected_failure(abort_code = 4, location = sui_clmm_package::position)]
fun test_burn_empty_revert_liquidity() {
    // Setup
    let mut scenario = test_scenario::begin(@0xA11CE);
    let pool_id = object::id_from_address(@0x123);
    let mut position = position::mint<X, Y>(pool_id, 10, 20, scenario.ctx());

    // Interact
    position::update(&mut position, signed_math::new_i128(1, false), 0, 0);
    position::burn_empty(position);
    scenario.end();
}

#[test, expected_failure(abort_code = 6, location = sui_clmm_package::position)]
fun test_burn_empty_revert_owed() {
    // Setup
    let mut scenario = test_scenario::begin(@0xA11CE);
    let pool_id = object::id_from_address(@0x123);
    let mut position = position::mint<X, Y>(pool_id, 10, 20, scenario.ctx());

    // Interact
    position::credit_owed(&mut position, 1, 0);
    position::burn_empty(position);
    scenario.end();
}
