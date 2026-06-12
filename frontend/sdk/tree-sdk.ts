import { ethers, Signer, Contract, TransactionReceipt } from "ethers";

// Tree SDK
// 0-decimals aware: all amounts are BigInt whole numbers.

const TREE_ABI = [
  "function balanceOf(address account) external view returns (uint256)",
  "function totalSupply() external view returns (uint256)",
  "function getVotes(address account) external view returns (uint256)",
  "function transfer(address to, uint256 amount) external returns (bool)",
  "function approve(address spender, uint256 amount) external returns (bool)",
  "function delegate(address delegatee) external",
  "function nonces(address owner) external view returns (uint256)",
  "function taxBps() external view returns (uint256)",
];

const STAKING_ABI = [
  "function stake(uint256 amount) external",
  "function unstake(uint256 amount) external",
  "function claimRewards() external",
  "function apyBps() external view returns (uint256)",
];

const GOVERNOR_ABI = [
  "function propose(address[] targets, uint256[] values, bytes[] calldatas, string description) external returns (uint256)",
  "function castVote(uint256 proposalId, uint8 support) external",
  "function state(uint256 proposalId) external view returns (uint8)",
];

export class TreeSDK {
  public treeAddress: string;
  public stakingAddress: string;
  public governorAddress: string;
  public signer: Signer | null = null;
  
  public treeContract: Contract;
  public stakingContract: Contract;
  public governorContract: Contract;

  constructor(
    providerOrSigner: Signer | ethers.Provider,
    treeAddress: string,
    stakingAddress: string,
    governorAddress: string
  ) {
    this.treeAddress = treeAddress;
    this.stakingAddress = stakingAddress;
    this.governorAddress = governorAddress;

    this.treeContract = new Contract(treeAddress, TREE_ABI, providerOrSigner);
    this.stakingContract = new Contract(stakingAddress, STAKING_ABI, providerOrSigner);
    this.governorContract = new Contract(governorAddress, GOVERNOR_ABI, providerOrSigner);

    if ((providerOrSigner as any).getAddress) {
      this.signer = providerOrSigner as Signer;
    }
  }

  async getBalance(address: string): Promise<bigint> {
    return this.treeContract.balanceOf(address);
  }

  async getTotalSupply(): Promise<bigint> {
    return this.treeContract.totalSupply();
  }

  async getVotingPower(address: string): Promise<bigint> {
    return this.treeContract.getVotes(address);
  }

  async previewTransfer(amount: bigint): Promise<{ gross: bigint; tax: bigint; net: bigint; taxRoundsToZero: boolean }> {
    const taxBps = await this.treeContract.taxBps();
    const tax = (amount * BigInt(taxBps)) / 10000n;
    return {
      gross: amount,
      tax,
      net: amount - tax,
      taxRoundsToZero: tax === 0n && taxBps > 0n,
    };
  }

  async transfer(to: string, amount: bigint): Promise<TransactionReceipt> {
    if (!this.signer) throw new Error("No signer connected");
    const tx = await this.treeContract.transfer(to, amount);
    return tx.wait();
  }

  async stake(amount: bigint): Promise<TransactionReceipt> {
    if (!this.signer) throw new Error("No signer connected");
    const tx = await this.stakingContract.stake(amount);
    return tx.wait();
  }

  async unstake(amount: bigint): Promise<TransactionReceipt> {
    if (!this.signer) throw new Error("No signer connected");
    const tx = await this.stakingContract.unstake(amount);
    return tx.wait();
  }

  async claimRewards(): Promise<TransactionReceipt> {
    if (!this.signer) throw new Error("No signer connected");
    const tx = await this.stakingContract.claimRewards();
    return tx.wait();
  }

  async delegate(delegatee: string): Promise<TransactionReceipt> {
    if (!this.signer) throw new Error("No signer connected");
    const tx = await this.treeContract.delegate(delegatee);
    return tx.wait();
  }

  async propose(
    targets: string[], values: bigint[], calldatas: string[], description: string
  ): Promise<{ proposalId: bigint; tx: TransactionReceipt }> {
    if (!this.signer) throw new Error("No signer connected");
    const txResponse = await this.governorContract.propose(targets, values, calldatas, description);
    const tx = await txResponse.wait();
    
    // In a real SDK, we parse the logs to get the proposal ID.
    // Assuming proposalId is 0 for placeholder
    return { proposalId: 0n, tx };
  }

  async castVote(proposalId: bigint, support: 0 | 1 | 2): Promise<TransactionReceipt> {
    if (!this.signer) throw new Error("No signer connected");
    const tx = await this.governorContract.castVote(proposalId, support);
    return tx.wait();
  }
}
