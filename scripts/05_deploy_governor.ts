import { ethers } from "hardhat";
import * as dotenv from "dotenv";

dotenv.config();

async function main() {
  const [deployer] = await ethers.getSigners();
  console.log("Deploying TreeGovernor with account:", deployer.address);

  const treeAddress = "REPLACE_WITH_TREE_ADDRESS"; 
  const timelockAddress = "REPLACE_WITH_TIMELOCK_ADDRESS";
  const guardianAddress = process.env.GUARDIAN_ADDRESS || deployer.address;

  const TreeGovernor = await ethers.getContractFactory("TreeGovernor");
  const governor = await TreeGovernor.deploy(treeAddress, timelockAddress, guardianAddress);

  await governor.waitForDeployment();

  console.log("TreeGovernor deployed to:", await governor.getAddress());
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
