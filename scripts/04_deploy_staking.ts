import { ethers } from "hardhat";

async function main() {
  const [deployer] = await ethers.getSigners();
  console.log("Deploying TreeStaking with account:", deployer.address);

  const treeAddress = "REPLACE_WITH_TREE_ADDRESS"; 

  const TreeStaking = await ethers.getContractFactory("TreeStaking");
  const staking = await TreeStaking.deploy(treeAddress);

  await staking.waitForDeployment();

  console.log("TreeStaking deployed to:", await staking.getAddress());
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
