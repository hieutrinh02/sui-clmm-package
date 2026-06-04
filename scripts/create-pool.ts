import 'dotenv/config';

import { decodeSuiPrivateKey } from '@mysten/sui/cryptography';
import { Ed25519Keypair } from '@mysten/sui/keypairs/ed25519';
import { getJsonRpcFullnodeUrl, SuiJsonRpcClient } from '@mysten/sui/jsonRpc';
import { Transaction } from '@mysten/sui/transactions';

const PACKAGE_ID = '0x714b99313c8d3ea296824915563ece711cf8c981c9cc93bb65550afe43ddb2d6';
const FACTORY_ID = '0xbafc371152ed4952515f8f773801ff2b4abd6f24d3915d6b3641a91b73743b63';
const ADMIN_CAP_ID = '0xaa3fdf120a1bda825579de2cf2620969e017a07fe382016648f36527163c9226';

const MOCK_X_PACKAGE_ID = '0xaa2673bd282ce77f33dcca330daa1ee01bfa76b0908feb189f5d066be907f9dc';
const MOCK_Y_PACKAGE_ID = '0x747ccff72f2379f24dcd9cc489789a8c5044b508d82a42a8832b978043aa41de';

const COIN_X_TYPE = `${MOCK_X_PACKAGE_ID}::mock_token::MOCK_TOKEN`;
const COIN_Y_TYPE = `${MOCK_Y_PACKAGE_ID}::mock_token::MOCK_TOKEN`;
const SQRT_PRICE_X64 = 18446744073709551616n;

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
const client = new SuiJsonRpcClient({
    network: 'testnet',
    url: getJsonRpcFullnodeUrl('testnet'),
});

const tx = new Transaction();
tx.moveCall({
    target: `${PACKAGE_ID}::factory::create_pool`,
    typeArguments: [COIN_X_TYPE, COIN_Y_TYPE],
    arguments: [
        tx.object(FACTORY_ID),
        tx.object(ADMIN_CAP_ID),
        tx.pure.u128(SQRT_PRICE_X64),
    ],
});

const result = await client.signAndExecuteTransaction({
    transaction: tx,
    signer: keypair,
    options: { showEffects: true },
});

if (result.effects?.status.status !== 'success') {
    throw new Error(`Create pool failed: ${result.effects?.status.error ?? 'unknown error'}`);
}

console.log('Pool created.');
console.log(`Digest: ${result.digest}`);
