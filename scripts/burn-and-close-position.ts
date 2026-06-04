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
const MAX_U64 = 18446744073709551615n;

function keypairFromPrivateKey(encoded: string) {
    const { scheme, secretKey } = decodeSuiPrivateKey(encoded);

    if (scheme !== 'ED25519') {
        throw new Error(`Unsupported Sui key scheme: ${scheme}. This script expects an Ed25519 private key.`);
    }

    return Ed25519Keypair.fromSecretKey(secretKey);
}

const privateKey = process.env.SUI_PRIVATE_KEY?.trim();

if (!privateKey) {
    throw new Error('Missing required env var: SUI_PRIVATE_KEY');
}

const keypair = keypairFromPrivateKey(privateKey);
const recipient = keypair.toSuiAddress();
const client = new SuiJsonRpcClient({
    network: 'testnet',
    url: getJsonRpcFullnodeUrl('testnet'),
});

const tx = new Transaction();
tx.moveCall({
    target: `${PACKAGE_ID}::router::burn_liquidity`,
    typeArguments: [COIN_X_TYPE, COIN_Y_TYPE],
    arguments: [
        tx.object(POOL_ID),
        tx.object(POSITION_ID),
    ],
});

tx.moveCall({
    target: `${PACKAGE_ID}::router::collect_position`,
    typeArguments: [COIN_X_TYPE, COIN_Y_TYPE],
    arguments: [
        tx.object(POOL_ID),
        tx.object(POSITION_ID),
        tx.pure.u64(MAX_U64),
        tx.pure.u64(MAX_U64),
        tx.pure.address(recipient),
    ],
});

tx.moveCall({
    target: `${PACKAGE_ID}::router::close_position`,
    typeArguments: [COIN_X_TYPE, COIN_Y_TYPE],
    arguments: [
        tx.object(POSITION_ID),
    ],
});

const result = await client.signAndExecuteTransaction({
    transaction: tx,
    signer: keypair,
    options: { showEffects: true },
});

if (result.effects?.status.status !== 'success') {
    throw new Error(`Burn and close failed: ${result.effects?.status.error ?? 'unknown error'}`);
}

console.log('Position burned, collected, and closed.');
console.log(`Digest: ${result.digest}`);
