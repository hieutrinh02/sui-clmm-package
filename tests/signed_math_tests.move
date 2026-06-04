#[test_only]
module sui_clmm_package::signed_math_tests;

use sui_clmm_package::signed_math;

#[test]
fun test_constructors_happy_path() {
    // Setup
    let zero_i32 = signed_math::new_i32(0, true);
    let zero_i128 = signed_math::new_i128(0, true);
    let zero_i256 = signed_math::new_i256(0, true);
    let positive = signed_math::new_i128(7, false);
    let negative = signed_math::new_i128(7, true);

    // Interact
    let zero_i32_value = signed_math::value_i32(zero_i32);
    let zero_i128_value = signed_math::value_i128(zero_i128);
    let zero_i256_value = signed_math::value_i256(zero_i256);
    let positive_value = signed_math::value_i128(positive);
    let negative_value = signed_math::value_i128(negative);

    // Assert
    assert!(zero_i32_value == 0);
    assert!(!signed_math::is_negative_i32(zero_i32));
    assert!(zero_i128_value == 0);
    assert!(!signed_math::is_negative_i128(zero_i128));
    assert!(zero_i256_value == 0);
    assert!(!signed_math::is_negative_i256(zero_i256));
    assert!(positive_value == 7);
    assert!(!signed_math::is_negative_i128(positive));
    assert!(negative_value == 7);
    assert!(signed_math::is_negative_i128(negative));
}

#[test]
fun test_negate_happy_path() {
    // Setup
    let positive_i32 = signed_math::new_i32(7, false);
    let negative_i128 = signed_math::new_i128(7, true);
    let zero_i256 = signed_math::zero_i256();

    // Interact
    let negative_i32 = signed_math::negate_i32(positive_i32);
    let positive_i128 = signed_math::negate_i128(negative_i128);
    let zero_i256 = signed_math::negate_i256(zero_i256);

    // Assert
    assert!(signed_math::value_i32(negative_i32) == 7);
    assert!(signed_math::is_negative_i32(negative_i32));
    assert!(signed_math::value_i128(positive_i128) == 7);
    assert!(!signed_math::is_negative_i128(positive_i128));
    assert!(signed_math::value_i256(zero_i256) == 0);
    assert!(!signed_math::is_negative_i256(zero_i256));
}

#[test]
fun test_unsigned_delta_to_signed_happy_path() {
    // Setup
    let positive_i128 = signed_math::new_i128(10, false);
    let negative_i128 = signed_math::new_i128(10, true);
    let positive_i256 = signed_math::new_i256(10, false);
    let negative_i256 = signed_math::new_i256(10, true);

    // Interact
    let i128_added_positive = signed_math::add_u128(positive_i128, 4);
    let i128_added_negative = signed_math::add_u128(negative_i128, 4);
    let i128_sub_positive = signed_math::sub_u128(positive_i128, 14);
    let i128_sub_negative = signed_math::sub_u128(negative_i128, 4);
    let i256_added_positive = signed_math::add_u256(positive_i256, 4);
    let i256_added_negative = signed_math::add_u256(negative_i256, 14);
    let i256_sub_positive = signed_math::sub_u256(positive_i256, 4);
    let i256_sub_negative = signed_math::sub_u256(negative_i256, 4);

    // Assert
    assert!(signed_math::value_i128(i128_added_positive) == 14);
    assert!(!signed_math::is_negative_i128(i128_added_positive));
    assert!(signed_math::value_i128(i128_added_negative) == 6);
    assert!(signed_math::is_negative_i128(i128_added_negative));
    assert!(signed_math::value_i128(i128_sub_positive) == 4);
    assert!(signed_math::is_negative_i128(i128_sub_positive));
    assert!(signed_math::value_i128(i128_sub_negative) == 14);
    assert!(signed_math::is_negative_i128(i128_sub_negative));
    assert!(signed_math::value_i256(i256_added_positive) == 14);
    assert!(!signed_math::is_negative_i256(i256_added_positive));
    assert!(signed_math::value_i256(i256_added_negative) == 4);
    assert!(!signed_math::is_negative_i256(i256_added_negative));
    assert!(signed_math::value_i256(i256_sub_positive) == 6);
    assert!(!signed_math::is_negative_i256(i256_sub_positive));
    assert!(signed_math::value_i256(i256_sub_negative) == 14);
    assert!(signed_math::is_negative_i256(i256_sub_negative));
}

#[test]
fun test_signed_arithmetic_happy_path() {
    // Setup
    let positive_10 = signed_math::new_i128(10, false);
    let negative_4 = signed_math::new_i128(4, true);
    let positive_4 = signed_math::new_i128(4, false);
    let positive_10_i256 = signed_math::new_i256(10, false);
    let negative_4_i256 = signed_math::new_i256(4, true);

    // Interact
    let sum = signed_math::add_i128(positive_10, negative_4);
    let diff = signed_math::sub_i128(positive_4, positive_10);
    let sum_i256 = signed_math::add_i256(positive_10_i256, negative_4_i256);
    let diff_i256 = signed_math::sub_i256(negative_4_i256, positive_10_i256);
    let product = signed_math::mul_i256_u256(signed_math::new_i256(3, true), 5);

    // Assert
    assert!(signed_math::value_i128(sum) == 6);
    assert!(!signed_math::is_negative_i128(sum));
    assert!(signed_math::value_i128(diff) == 6);
    assert!(signed_math::is_negative_i128(diff));
    assert!(signed_math::value_i256(sum_i256) == 6);
    assert!(!signed_math::is_negative_i256(sum_i256));
    assert!(signed_math::value_i256(diff_i256) == 14);
    assert!(signed_math::is_negative_i256(diff_i256));
    assert!(signed_math::value_i256(product) == 15);
    assert!(signed_math::is_negative_i256(product));
}

#[test]
fun test_add_delta_u128_happy_path() {
    // Setup
    let positive_delta = signed_math::new_i128(4, false);
    let negative_delta = signed_math::new_i128(4, true);

    // Interact
    let increased = signed_math::add_delta_u128(10, positive_delta, 99);
    let decreased = signed_math::add_delta_u128(10, negative_delta, 99);

    // Assert
    assert!(increased == 14);
    assert!(decreased == 6);
}

#[test, expected_failure(abort_code = 99, location = sui_clmm_package::signed_math)]
fun test_add_delta_u128_revert_underflow() {
    // Setup
    let delta = signed_math::new_i128(4, true);

    // Interact
    signed_math::add_delta_u128(3, delta, 99);
}

#[test]
fun test_from_i32_times_u64_happy_path() {
    // Setup
    let negative_i32 = signed_math::new_i32(7, true);

    // Interact
    let result = signed_math::from_i32_times_u64(negative_i32, 5);

    // Assert
    assert!(signed_math::value_i128(result) == 35);
    assert!(signed_math::is_negative_i128(result));
}
