import 'dotenv/config';

import { decodeSuiPrivateKey } from '@mysten/sui/cryptography';
import { Ed25519Keypair } from '@mysten/sui/keypairs/ed25519';
import { getJsonRpcFullnodeUrl, SuiJsonRpcClient } from '@mysten/sui/jsonRpc';
import { Transaction } from '@mysten/sui/transactions';

const PACKAGE_ID = '0x714b99313c8d3ea296824915563ece711cf8c981c9cc93bb65550afe43ddb2d6';
const POOL_ID = '0x942aa4cfea244483410ec1ecce5b46e8ec7c3fe612dc63c94b6a87c91151a0e0';
const POSITION_ID = '0x99609f774565f4c3caf5b0c3016d0171adb73d18ee2eca333d4790caa5342999';

const MOCK_X_PACKAGE_ID = '0xaa2673bd282ce77f33dcca330daa1ee01bfa76b0908feb189f5d066be907f9dc';
const MOCK_Y_PACKAGE_ID = '0x747ccff72f2379f24dcd9cc489789a8c5044b508d82a42a8832b978043aa41de';

const COIN_X_TYPE = `${MOCK_X_PACKAGE_ID}::mock_token::MOCK_TOKEN`;
const COIN_Y_TYPE = `${MOCK_Y_PACKAGE_ID}::mock_token::MOCK_TOKEN`;
const LIQUIDITY_DELTA = 1000000000000n;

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

const coinXObjectId = await getCoinObjectId(client, sender, COIN_X_TYPE);
const coinYObjectId = await getCoinObjectId(client, sender, COIN_Y_TYPE);

const tx = new Transaction();
tx.moveCall({
    target: `${PACKAGE_ID}::router::increase_liquidity`,
    typeArguments: [COIN_X_TYPE, COIN_Y_TYPE],
    arguments: [
        tx.object(POOL_ID),
        tx.object(POSITION_ID),
        tx.object(coinXObjectId),
        tx.object(coinYObjectId),
        tx.pure.u128(LIQUIDITY_DELTA),
    ],
});

const result = await client.signAndExecuteTransaction({
    transaction: tx,
    signer: keypair,
    options: { showEffects: true },
});

if (result.effects?.status.status !== 'success') {
    throw new Error(`Increase liquidity failed: ${result.effects?.status.error ?? 'unknown error'}`);
}

console.log('Liquidity increased.');
console.log(`Digest: ${result.digest}`);
