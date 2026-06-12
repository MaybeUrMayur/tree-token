import { ethers } from "hardhat";
import * as dotenv from "dotenv";

dotenv.config();

async function main() {
  const [deployer] = await ethers.getSigners();
  console.log("Revoking deployer admin with account:", deployer.address);

  const treeAddress = "REPLACE_WITH_TREE_ADDRESS";
  const tree = await ethers.getContractAt("Tree", treeAddress);
  const multisigAddress = process.env.MULTISIG_ADDRESS || deployer.address;

  const ADMIN_ROLE = await tree.ADMIN_ROLE();

  if (deployer.address !== multisigAddress) {
    console.log("Proposing Admin transfer to multisig...");
    await tree.proposeAdminTransfer(multisigAddress);
    
    // Multisig needs to accept the transfer in a separate transaction manually.
    console.log("Multisig needs to call acceptAdminTransfer(). Script cannot force this.");
  } else {
    console.log("Deployer IS multisig, no transfer needed in test.");
  }
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
