import { ethers } from "hardhat";
import * as dotenv from "dotenv";

dotenv.config();

async function main() {
  const [deployer] = await ethers.getSigners();
  console.log("Deploying Tree Token with account:", deployer.address);

  const treasuryAddress = process.env.TREASURY_ADDRESS || deployer.address;

  const Tree = await ethers.getContractFactory("Tree");
  const tree = await Tree.deploy(treasuryAddress);

  await tree.waitForDeployment();

  console.log("Tree Token deployed to:", await tree.getAddress());
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
