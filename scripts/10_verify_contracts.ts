import { run } from "hardhat";

async function main() {
  console.log("Verifying contracts on Polygonscan...");

  const treeAddress = "REPLACE_WITH_TREE_ADDRESS";
  const timelockAddress = "REPLACE_WITH_TIMELOCK_ADDRESS";
  
  // Verify Tree
  try {
    await run("verify:verify", {
      address: treeAddress,
      constructorArguments: ["0x0000000000000000000000000000000000000000"], // treasury
    });
  } catch (error) {
    console.error("Verification failed for Tree:", error);
  }

  console.log("Verification complete.");
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
