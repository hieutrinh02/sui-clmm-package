import 'dotenv/config';

import { decodeSuiPrivateKey } from '@mysten/sui/cryptography';
import { Ed25519Keypair } from '@mysten/sui/keypairs/ed25519';
import { getJsonRpcFullnodeUrl, SuiJsonRpcClient } from '@mysten/sui/jsonRpc';
import { Transaction } from '@mysten/sui/transactions';

const PACKAGE_ID = '0x714b99313c8d3ea296824915563ece711cf8c981c9cc93bb65550afe43ddb2d6';
const POOL_ID = '0x942aa4cfea244483410ec1ecce5b46e8ec7c3fe612dc63c94b6a87c91151a0e0';

const MOCK_X_PACKAGE_ID = '0xaa2673bd282ce77f33dcca330daa1ee01bfa76b0908feb189f5d066be907f9dc';
const MOCK_Y_PACKAGE_ID = '0x747ccff72f2379f24dcd9cc489789a8c5044b508d82a42a8832b978043aa41de';

const COIN_X_TYPE = `${MOCK_X_PACKAGE_ID}::mock_token::MOCK_TOKEN`;
const COIN_Y_TYPE = `${MOCK_Y_PACKAGE_ID}::mock_token::MOCK_TOKEN`;

const SWAP_X_FOR_Y = false;
const INPUT_AMOUNT = 10000000000n;
const MIN_AMOUNT_OUT = 0n;

const MIN_SQRT_PRICE_LIMIT_X64 = 4295048018n;
const MAX_SQRT_PRICE_LIMIT_X64 = 79226673515401279992447579061n;

function keypairFromPrivateKey(encoded: string) {
    const { scheme, secretKey } = decodeSuiPrivateKey(encoded);

    if (scheme !== 'ED25519') {
        throw new Error(`Unsupported Sui key scheme: ${scheme}. This script expects an Ed25519 private key.`);
    }

    return Ed25519Keypair.fromSecretKey(secretKey);
}

async function getCoinObjectId(client: SuiJsonRpcClient, owner: string, coinType: string) {
    const coins = await client.getCoins({ owner, coinType, limit: 50 });
    const coin = coins.data.sort((a, b) => {
        const balanceA = BigInt(a.balance);
        const balanceB = BigInt(b.balance);
        return balanceA < balanceB ? 1 : balanceA > balanceB ? -1 : 0;
    })[0];

    if (!coin) {
        throw new Error(`No coin found for ${coinType}`);
    }

    if (BigInt(coin.balance) < INPUT_AMOUNT) {
        throw new Error(`Insufficient balance for ${coinType}`);
    }

    return coin.coinObjectId;
}

const privateKey = process.env.SUI_PRIVATE_KEY?.trim();

if (!privateKey) {
    throw new Error('Missing required env var: SUI_PRIVATE_KEY');
}

const keypair = keypairFromPrivateKey(privateKey);
const sender = keypair.toSuiAddress();
const client = new SuiJsonRpcClient({
    network: 'testnet',
    url: getJsonRpcFullnodeUrl('testnet'),
});

const coinTypeIn = SWAP_X_FOR_Y ? COIN_X_TYPE : COIN_Y_TYPE;
const coinObjectId = await getCoinObjectId(client, sender, coinTypeIn);

const tx = new Transaction();
const [coinIn] = tx.splitCoins(tx.object(coinObjectId), [tx.pure.u64(INPUT_AMOUNT)]);

tx.moveCall({
    target: `${PACKAGE_ID}::router::${SWAP_X_FOR_Y ? 'swap_exact_x_for_y' : 'swap_exact_y_for_x'}`,
    typeArguments: [COIN_X_TYPE, COIN_Y_TYPE],
    arguments: [
        tx.object(POOL_ID),
        coinIn,
        tx.pure.u64(MIN_AMOUNT_OUT),
        tx.pure.u128(SWAP_X_FOR_Y ? MIN_SQRT_PRICE_LIMIT_X64 : MAX_SQRT_PRICE_LIMIT_X64),
        tx.pure.address(sender),
    ],
});

const result = await client.signAndExecuteTransaction({
    transaction: tx,
    signer: keypair,
    options: { showEffects: true },
});

if (result.effects?.status.status !== 'success') {
    throw new Error(`Swap failed: ${result.effects?.status.error ?? 'unknown error'}`);
}

console.log('Swap executed.');
console.log(`Digest: ${result.digest}`);
