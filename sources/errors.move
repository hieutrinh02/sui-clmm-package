module sui_clmm_package::errors;

const EInvalidTick: u64 = 0;
const EInvalidTickRange: u64 = 1;
const ETickNotAligned: u64 = 2;
const EInvalidSqrtPrice: u64 = 3;
const EInvalidLiquidity: u64 = 4;
const EWrongPool: u64 = 5;
const EInvalidAmount: u64 = 6;
const ESlippage: u64 = 7;
const EInsufficientLiquidity: u64 = 8;
const EMaxLiquidityPerTickExceeded: u64 = 9;
const EPoolAlreadyExists: u64 = 10;
const EIdenticalCoinTypes: u64 = 11;

public fun invalid_tick(): u64 { EInvalidTick }

public fun invalid_tick_range(): u64 { EInvalidTickRange }

public fun tick_not_aligned(): u64 { ETickNotAligned }

public fun invalid_sqrt_price(): u64 { EInvalidSqrtPrice }

public fun invalid_liquidity(): u64 { EInvalidLiquidity }

public fun wrong_pool(): u64 { EWrongPool }

public fun invalid_amount(): u64 { EInvalidAmount }

public fun slippage(): u64 { ESlippage }

public fun insufficient_liquidity(): u64 { EInsufficientLiquidity }

public fun max_liquidity_per_tick_exceeded(): u64 { EMaxLiquidityPerTickExceeded }

public fun pool_already_exists(): u64 { EPoolAlreadyExists }

public fun identical_coin_types(): u64 { EIdenticalCoinTypes }
