import { ethers } from "hardhat";

async function main() {
  const [deployer] = await ethers.getSigners();
  console.log("Deploying TreeTimelock with account:", deployer.address);

  // For initial deployment, deployer is proposer, executor, and guardian.
  // We will transfer these to the multisig in later scripts.
  const TreeTimelock = await ethers.getContractFactory("TreeTimelock");
  const timelock = await TreeTimelock.deploy(deployer.address, deployer.address, deployer.address);

  await timelock.waitForDeployment();

  console.log("TreeTimelock deployed to:", await timelock.getAddress());
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
