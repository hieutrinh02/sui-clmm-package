import "dotenv/config";

import { decodeSuiPrivateKey } from "@mysten/sui/cryptography";
import { Ed25519Keypair } from "@mysten/sui/keypairs/ed25519";
import { getJsonRpcFullnodeUrl, SuiJsonRpcClient } from "@mysten/sui/jsonRpc";
import { Transaction } from "@mysten/sui/transactions";

const MOCK_COIN_PACKAGE_ID = "0x747ccff72f2379f24dcd9cc489789a8c5044b508d82a42a8832b978043aa41de";
const TREASURY_CAP_ID = "0xef9c05bdcc2dc4783c82274deb5c4e3079090672fd16aae25982dbb798df5eec";
const MINT_AMOUNT = 1000000000000n;

function keypairFromPrivateKey(encoded: string) {
    const { scheme, secretKey } = decodeSuiPrivateKey(encoded);

    if (scheme !== "ED25519") {
        throw new Error(
            `Unsupported Sui key scheme: ${scheme}. This script expects an Ed25519 private key.`,
        );
    }

    return Ed25519Keypair.fromSecretKey(secretKey);
}

const privateKey = process.env.SUI_PRIVATE_KEY?.trim();

if (!privateKey) {
    throw new Error("Missing required env var: SUI_PRIVATE_KEY");
}

const keypair = keypairFromPrivateKey(privateKey);
const recipient = keypair.toSuiAddress();
const client = new SuiJsonRpcClient({
    network: "testnet",
    url: getJsonRpcFullnodeUrl("testnet"),
});

const tx = new Transaction();
tx.moveCall({
    target: `${MOCK_COIN_PACKAGE_ID}::mock_token::mint`,
    arguments: [
        tx.object(TREASURY_CAP_ID),
        tx.pure.u64(MINT_AMOUNT),
        tx.pure.address(recipient),
    ],
});

const result = await client.signAndExecuteTransaction({
    transaction: tx,
    signer: keypair,
    options: { showEffects: true },
});

if (result.effects?.status.status !== "success") {
    throw new Error(
        `Mint failed: ${result.effects?.status.error ?? "unknown error"}`,
    );
}

console.log("Mock token minted.");
console.log(`Digest: ${result.digest}`);
