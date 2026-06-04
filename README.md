<h1 align="center">Sui CLMM Package</h1>

<p align="center">
  <a href="./LICENSE">
    <img src="https://img.shields.io/badge/License-GPL--2.0--or--later-green" />
  </a>
  <img src="https://img.shields.io/badge/status-educational-blue" />
  <img src="https://img.shields.io/badge/version-v0.1.0-blue" />
  <img src="https://img.shields.io/badge/Sui-Move-6fbcf0" />
</p>

## ✨ Overview

This repository contains a concentrated liquidity market maker (CLMM) implementation on Sui, written in Move.

The goal of this project is to explore:

- Shared object protocol design on Sui
- Typed coin pair pools
- Tick-based concentrated liquidity ranges
- Q64.64 sqrt-price accounting
- Tick bitmap traversal
- Fee growth accounting for liquidity providers
- Exact-input CLMM swap mechanics
- Position lifecycle management with owned position objects

This project is inspired by concentrated liquidity AMMs such as Uniswap v3. It is not affiliated with, endorsed by, or sponsored by Uniswap Labs.

The backend lives in [`sui-clmm-be`](https://github.com/hieutrinh02/sui-clmm-be).

## 🌐 Deployed Package

Testnet

- Package ID: `0x714b99313c8d3ea296824915563ece711cf8c981c9cc93bb65550afe43ddb2d6`
- Factory ID: `0xbafc371152ed4952515f8f773801ff2b4abd6f24d3915d6b3641a91b73743b63`

Example mock coin types used by the scripts:

- Mock Token X: `0xaa2673bd282ce77f33dcca330daa1ee01bfa76b0908feb189f5d066be907f9dc::mock_token::MOCK_TOKEN`
- Mock Token Y: `0x747ccff72f2379f24dcd9cc489789a8c5044b508d82a42a8832b978043aa41de::mock_token::MOCK_TOKEN`

## 📄 High-level Protocol Design

- **Factory**: Shared protocol object that creates typed CLMM pools and prevents duplicate pairs.
- **AdminCap**: Owned capability required for pool creation.
- **Pool<X, Y>**: Shared pool object that stores fee config, sqrt price, active liquidity, token balances, tick table, and tick bitmap.
- **Position<X, Y>**: Owned liquidity position object containing pool ID, tick range, liquidity, fee checkpoints, and owed tokens.
- **Tick Table**: Dynamic table keyed by encoded ticks, storing gross liquidity, net liquidity, and outside fee growth.
- **Tick Bitmap**: Dynamic table of `u256` words used to locate initialized ticks during swaps.
- **Router**: User-facing entrypoints for minting positions, modifying liquidity, collecting owed tokens, closing positions, and swapping.

## 🚀 Features

- **Create Pool**
  - Creates a shared `Pool<X, Y>`.
  - Uses a factory object to track pair existence.
  - Requires the configured `AdminCap`.

- **Mint Position**
  - Creates an owned `Position<X, Y>`.
  - Adds initial liquidity into a tick range.
  - Refunds unused deposit amounts.

- **Increase Liquidity**
  - Adds liquidity to an existing position.
  - Reuses the position's existing tick range.
  - Updates pool liquidity and tick accounting.

- **Decrease Liquidity**
  - Removes liquidity from an existing position.
  - Credits principal into the position's owed-token counters.

- **Collect Position**
  - Transfers owed token X and token Y from the pool to a recipient.
  - Can be paired with `poke_position` to accrue fees before collection.

- **Burn And Close Position**
  - Burns all remaining liquidity.
  - Collects owed principal and fees.
  - Destroys the empty position object.

- **Swap**
  - Supports exact-input X to Y and Y to X swaps.
  - Walks initialized ticks through the bitmap.
  - Updates price, active liquidity, and fee growth.

## 🧮 CLMM Math Model

The pool tracks price as a Q64.64 square-root price:

$$
\sqrt{P}_{x64} = \sqrt{P} \cdot 2^{64}
$$

For a liquidity amount $L$ between two sqrt prices $p_a$ and $p_b$, token deltas are:

$$
\Delta x = L \cdot \frac{p_b - p_a}{p_b \cdot p_a}
$$

$$
\Delta y = L \cdot (p_b - p_a)
$$

### Swap

For exact X input, adding token X moves sqrt price down:

$$
p_{next} = \frac{L \cdot 2^{64} \cdot p}{L \cdot 2^{64} + dx \cdot p}
$$

For exact Y input, adding token Y moves sqrt price up:

$$
p_{next} = p + \frac{dy \cdot 2^{64}}{L}
$$

The default pool fee is 30 basis points. Fees are removed from input before price movement and accumulated into global fee-growth counters.

## 🔐 Invariants

The protocol is designed against the following core invariants:

- Pool uniqueness: A typed pair can only be created once under the factory.
- Coin type safety: Pool, position, and router calls preserve the `X, Y` type pairing.
- Tick validity: Liquidity ranges must use valid, ordered, tick-spacing-aligned ticks.
- Liquidity accounting: Pool active liquidity changes only when the current price is inside a position range or crosses initialized ticks.
- Tick accounting: Tick gross liquidity, net liquidity, and initialized bitmap state remain consistent across mint, increase, decrease, and burn flows.
- Fee growth accounting: Fee growth is accumulated globally and checkpointed per position.
- Custody accounting: Pool token balances are updated through typed `Balance<X>` and `Balance<Y>` custody.
- Slippage safety: Swaps abort when output is lower than the requested minimum.
- Empty position safety: A position can only be closed after liquidity and owed tokens are zero.

## 🛡️ Security Defenses

The current implementation includes the following defensive checks:

- Admin-gated pool creation through `AdminCap`.
- Duplicate pool prevention in the factory.
- Identical coin type rejection during pool creation.
- Tick range validation for all liquidity modifications.
- Position-to-pool linkage validation before modifying liquidity.
- Max liquidity per tick enforcement.
- Exact-input swap price-limit validation.
- Checked arithmetic through explicit aborts for invalid liquidity, slippage, insufficient liquidity, and invalid amounts.
- Typed coin custody using Sui `Coin<T>` and `Balance<T>`.
- Extensive unit tests covering happy paths and negative paths.

## 🧪 Test Coverage

The codebase includes tests for:

- CLMM amount delta math
- Tick math and tick bitmap behavior
- Pool creation and state transitions
- Position mint, update, collect, and close flows
- Swap step behavior
- Event emission

Total: **88 test cases**

## 🧰 Tech Stack

- Blockchain: Sui
- Smart contract language: Move
- Package edition: Move 2024
- Client scripts: TypeScript
- Sui SDK: `@mysten/sui`

## 🛠 Build, Test & Scripts

Prerequisites

- Sui CLI
- Node.js
- A funded Sui testnet wallet
- An Ed25519 Sui private key exported as `SUI_PRIVATE_KEY`

Build the Move package:

```bash
sui move build
```

Run tests:

```bash
sui move test
```

Install script dependencies:

```bash
npm install
```

Create a local `.env` from `.env.example` and set `SUI_PRIVATE_KEY`.

Run testnet interaction scripts:

```bash
npm run create-pool
npm run mint-position
npm run increase-liquidity
npm run decrease-liquidity
npm run poke-and-collect-position
npm run burn-and-close-position
npm run swap
```

Notes

- Scripts intentionally use hardcoded testnet constants near the top of each file.
- Update object IDs before running against a new package, pool, position, or mock coin.

## ⚙️ Limitations

This implementation is intentionally scoped as an educational CLMM rather than a production-ready exchange.

- Tick bitmap traversal is simple and bounded, but not gas-optimized for large bitmap scanning.
- Swaps do not intentionally walk through zero-liquidity gaps to search for distant liquidity. If active liquidity is exhausted, the swap may stop with gas limits.

## ⚠️ Disclaimer

This code is for educational purposes only, has not been audited, and is provided without any warranties or guarantees. Do not use it in production or with real funds.

## 📜 License

This project is licensed under the GNU General Public License v2.0 or later. See [LICENSE](./LICENSE).
