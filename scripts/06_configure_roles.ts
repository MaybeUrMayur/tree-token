import { ethers } from "hardhat";

async function main() {
  const [deployer] = await ethers.getSigners();
  console.log("Configuring roles with account:", deployer.address);

  const treeAddress = "REPLACE_WITH_TREE_ADDRESS";
  const stakingAddress = "REPLACE_WITH_STAKING_ADDRESS";
  const multisigAddress = process.env.MULTISIG_ADDRESS || deployer.address;

  const tree = await ethers.getContractAt("Tree", treeAddress);

  const MINTER_ROLE = await tree.MINTER_ROLE();
  const PAUSER_ROLE = await tree.PAUSER_ROLE();
  const TAXER_ROLE = await tree.TAXER_ROLE();

  console.log("Granting MINTER_ROLE to TreeStaking (if needed) and PAUSER/TAXER to Multisig...");
  
  await tree.grantRole(PAUSER_ROLE, multisigAddress);
  await tree.grantRole(TAXER_ROLE, multisigAddress);

  console.log("Roles configured.");
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
