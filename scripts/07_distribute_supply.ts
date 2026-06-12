import { ethers } from "hardhat";
import * as dotenv from "dotenv";

dotenv.config();

async function main() {
  const [deployer] = await ethers.getSigners();
  console.log("Distributing supply with account:", deployer.address);

  const treeAddress = "REPLACE_WITH_TREE_ADDRESS";
  const tree = await ethers.getContractAt("Tree", treeAddress);

  // Example distribution based on tokenomics
  // Public sale: 40,000 (40%)
  // Team: 20,000 (20%) - sent to vesting
  // Treasury: 15,000 (15%) - sent to vesting
  // Staking rewards: 10,000 (10%)
  // Ecosystem grants: 10,000 (10%) - sent to vesting
  // Airdrop: 5,000 (5%)

  console.log("This script would read from beneficiaries.csv and allocate tokens.");
  console.log("For testnet, we assume the deployer holds all tokens initially and mints to respective wallets.");
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
