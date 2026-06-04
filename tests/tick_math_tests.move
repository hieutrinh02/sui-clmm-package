#[test_only]
module sui_clmm_package::tick_math_tests;

use sui_clmm_package::constants;
use sui_clmm_package::signed_math;
use sui_clmm_package::tick_math;

#[test]
fun test_encode_decode_tick_happy_path() {
    // Setup
    let raw_negative = signed_math::new_i32(60, true);
    let raw_zero = signed_math::zero_i32();
    let raw_positive = signed_math::new_i32(60, false);

    // Interact
    let negative = tick_math::encode_tick(raw_negative);
    let zero = tick_math::encode_tick(raw_zero);
    let positive = tick_math::encode_tick(raw_positive);
    let negative_decoded = tick_math::decode_tick(negative);
    let positive_decoded = tick_math::decode_tick(positive);

    // Assert
    assert!(negative == constants::tick_offset() - 60);
    assert!(zero == constants::tick_offset());
    assert!(positive == constants::tick_offset() + 60);
    assert!(signed_math::value_i32(negative_decoded) == 60);
    assert!(signed_math::is_negative_i32(negative_decoded));
    assert!(signed_math::value_i32(positive_decoded) == 60);
    assert!(!signed_math::is_negative_i32(positive_decoded));
}

#[test, expected_failure(abort_code = 0, location = sui_clmm_package::tick_math)]
fun test_encode_tick_revert_invalid_tick() {
    // Setup
    let raw_tick = signed_math::new_i32(constants::max_tick_abs() + 1, false);

    // Interact
    tick_math::encode_tick(raw_tick);
}

#[test]
fun test_assert_valid_range_happy_path() {
    // Setup
    let lower = tick_math::encode_tick(signed_math::new_i32(120, true));
    let upper = tick_math::encode_tick(signed_math::new_i32(180, false));

    // Interact
    tick_math::assert_valid_range(lower, upper, constants::default_tick_spacing());

    // Assert
    assert!(tick_math::is_valid_tick(lower));
    assert!(tick_math::is_valid_tick(upper));
    assert!(tick_math::is_aligned_tick(lower, constants::default_tick_spacing()));
    assert!(tick_math::is_aligned_tick(upper, constants::default_tick_spacing()));
}

#[test, expected_failure(abort_code = 1, location = sui_clmm_package::tick_math)]
fun test_assert_valid_range_revert_inverted() {
    // Setup
    let lower = tick_math::encode_tick(signed_math::new_i32(180, false));
    let upper = tick_math::encode_tick(signed_math::new_i32(120, true));

    // Interact
    tick_math::assert_valid_range(lower, upper, constants::default_tick_spacing());
}

#[test, expected_failure(abort_code = 2, location = sui_clmm_package::tick_math)]
fun test_assert_valid_range_revert_unaligned() {
    // Setup
    let lower = tick_math::encode_tick(signed_math::new_i32(1, true));
    let upper = tick_math::encode_tick(signed_math::new_i32(60, false));

    // Interact
    tick_math::assert_valid_range(lower, upper, constants::default_tick_spacing());
}

#[test]
fun test_sqrt_price_at_tick_happy_path() {
    // Setup
    let tick_0 = tick_math::encode_tick(signed_math::new_i32(0, false));
    let tick_neg_120120 = tick_math::encode_tick(signed_math::new_i32(120120, true));
    let tick_neg_7260 = tick_math::encode_tick(signed_math::new_i32(7260, true));
    let tick_neg_960 = tick_math::encode_tick(signed_math::new_i32(960, true));
    let tick_neg_60 = tick_math::encode_tick(signed_math::new_i32(60, true));
    let tick_pos_60 = tick_math::encode_tick(signed_math::new_i32(60, false));
    let tick_pos_960 = tick_math::encode_tick(signed_math::new_i32(960, false));
    let tick_pos_7260 = tick_math::encode_tick(signed_math::new_i32(7260, false));
    let tick_pos_120120 = tick_math::encode_tick(signed_math::new_i32(120120, false));

    // Interact
    let tick_0_price = tick_math::sqrt_price_at_tick_x64(tick_0);
    let tick_neg_120120_price = tick_math::sqrt_price_at_tick_x64(tick_neg_120120);
    let tick_neg_7260_price = tick_math::sqrt_price_at_tick_x64(tick_neg_7260);
    let tick_neg_960_price = tick_math::sqrt_price_at_tick_x64(tick_neg_960);
    let tick_neg_60_price = tick_math::sqrt_price_at_tick_x64(tick_neg_60);
    let tick_pos_60_price = tick_math::sqrt_price_at_tick_x64(tick_pos_60);
    let tick_pos_960_price = tick_math::sqrt_price_at_tick_x64(tick_pos_960);
    let tick_pos_7260_price = tick_math::sqrt_price_at_tick_x64(tick_pos_7260);
    let tick_pos_120120_price = tick_math::sqrt_price_at_tick_x64(tick_pos_120120);

    // Assert
    assert!(tick_0_price == constants::q64());
    assert!(tick_0_price == 18446744073709551616u128);
    assert!(tick_neg_120120_price == 45465029176238341u128);
    assert!(tick_neg_7260_price == 12831537794674967874u128);
    assert!(tick_neg_960_price == 17582257232778080629u128);
    assert!(tick_neg_60_price == 18391489527427947883u128);
    assert!(tick_pos_60_price == 18502164624211761448u128);
    assert!(tick_pos_960_price == 19353736122490583313u128);
    assert!(tick_pos_7260_price == 26519219470495123284u128);
    assert!(tick_pos_120120_price == 7484485836397137297179u128);
}

#[test, expected_failure(abort_code = 0, location = sui_clmm_package::tick_math)]
fun test_sqrt_price_at_tick_revert_invalid_tick() {
    // Setup
    let invalid_tick = constants::max_encoded_tick() + 1;

    // Interact
    tick_math::sqrt_price_at_tick_x64(invalid_tick);
}

#[test]
fun test_tick_at_sqrt_price_happy_path() {
    // Setup
    let tick_0_price = 18446744073709551616u128;
    let tick_neg_120120_price = 45465029176238341u128;
    let tick_neg_7260_price = 12831537794674967874u128;
    let tick_neg_960_price = 17582257232778080629u128;
    let tick_neg_60_price = 18391489527427947883u128;
    let tick_pos_60_price = 18502164624211761448u128;
    let tick_pos_960_price = 19353736122490583313u128;
    let tick_pos_7260_price = 26519219470495123284u128;
    let tick_pos_120120_price = 7484485836397137297179u128;

    // Interact
    let tick_0 = tick_math::tick_at_sqrt_price_x64(tick_0_price);
    let tick_neg_120120 = tick_math::tick_at_sqrt_price_x64(tick_neg_120120_price);
    let tick_neg_7260 = tick_math::tick_at_sqrt_price_x64(tick_neg_7260_price);
    let tick_neg_960 = tick_math::tick_at_sqrt_price_x64(tick_neg_960_price);
    let tick_neg_60 = tick_math::tick_at_sqrt_price_x64(tick_neg_60_price);
    let tick_pos_60 = tick_math::tick_at_sqrt_price_x64(tick_pos_60_price);
    let tick_pos_960 = tick_math::tick_at_sqrt_price_x64(tick_pos_960_price);
    let tick_pos_7260 = tick_math::tick_at_sqrt_price_x64(tick_pos_7260_price);
    let tick_pos_120120 = tick_math::tick_at_sqrt_price_x64(tick_pos_120120_price);

    // Assert
    assert!(tick_0 == tick_math::encode_tick(signed_math::new_i32(0, false)));
    assert!(tick_neg_120120 == tick_math::encode_tick(signed_math::new_i32(120120, true)));
    assert!(tick_neg_7260 == tick_math::encode_tick(signed_math::new_i32(7260, true)));
    assert!(tick_neg_960 == tick_math::encode_tick(signed_math::new_i32(960, true)));
    assert!(tick_neg_60 == tick_math::encode_tick(signed_math::new_i32(60, true)));
    assert!(tick_pos_60 == tick_math::encode_tick(signed_math::new_i32(60, false)));
    assert!(tick_pos_960 == tick_math::encode_tick(signed_math::new_i32(960, false)));
    assert!(tick_pos_7260 == tick_math::encode_tick(signed_math::new_i32(7260, false)));
    assert!(tick_pos_120120 == tick_math::encode_tick(signed_math::new_i32(120120, false)));
}

#[test, expected_failure(abort_code = 3, location = sui_clmm_package::tick_math)]
fun test_tick_at_sqrt_price_revert_invalid_price() {
    // Setup
    let invalid_price = tick_math::min_sqrt_price_x64() - 1;

    // Interact
    tick_math::tick_at_sqrt_price_x64(invalid_price);
}
