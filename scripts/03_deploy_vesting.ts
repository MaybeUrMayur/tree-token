import { ethers } from "hardhat";
import * as dotenv from "dotenv";

dotenv.config();

async function main() {
  const [deployer] = await ethers.getSigners();
  console.log("Deploying TreeVesting with account:", deployer.address);

  const treeAddress = "REPLACE_WITH_TREE_ADDRESS"; // Normally read from config or previous script output
  const treasuryAddress = process.env.TREASURY_ADDRESS || deployer.address;

  const TreeVesting = await ethers.getContractFactory("TreeVesting");
  const vesting = await TreeVesting.deploy(treeAddress, treasuryAddress);

  await vesting.waitForDeployment();

  console.log("TreeVesting deployed to:", await vesting.getAddress());
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
