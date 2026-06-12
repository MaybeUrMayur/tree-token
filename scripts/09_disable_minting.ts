import { ethers } from "hardhat";

async function main() {
  const [deployer] = await ethers.getSigners();
  console.log("Disabling minting with account:", deployer.address);

  const treeAddress = "REPLACE_WITH_TREE_ADDRESS";
  const tree = await ethers.getContractAt("Tree", treeAddress);

  console.log("Disabling minting permanently...");
  await tree.disableMinting();
  console.log("Minting disabled.");
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
