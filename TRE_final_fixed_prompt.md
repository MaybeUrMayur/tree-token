# Tree Token (TRE) — Production-Grade ERC-20 on Polygon
## FINAL FIXED PROMPT — v3.0 (All 20 bugs corrected)

---

## FIXES APPLIED (audit trail — do not remove)

| # | Category | Original error | Fix applied |
|---|----------|---------------|-------------|
| 1 | MATH BUG | "Use 1e18 precision scaling" contradicts "use 1e4, not 1e18" | 1e18 is INTERNAL calc multiplier only; clarified throughout |
| 2 | MATH BUG | Formula `principal * APY * (timeStaked / 365 days)` divides before multiply → always 0 | Fixed order: `(principal * APY_BPS * timeElapsed) / (10000 * 365 days)` |
| 3 | 0-DEC EDGE | Tax rounds to 0 for small transfers — undocumented | Explicitly documented as known behavior; not a bug |
| 4 | 0-DEC EDGE | Staking reward truncation undocumented | Added minimum effective stake formula and threshold |
| 5 | SECURITY TYPO | ECDSA s-value check: `681B20A1` is wrong | Corrected to canonical `681B20A0` (secp256k1 n/2) |
| 6 | FAKE TOOL | `4nalyzer3` is not a real tool | Replaced with `4naly3er` (correct name + GitHub URL) |
| 7 | WRONG PATH | Contract size check uses `out/*.json` (Foundry output) | Fixed to Hardhat: `npx hardhat size-contracts` |
| 8 | SCOPE | "All state-changing functions emit events" too broad | Scoped to external/public functions only |
| 9 | BAD EXCEPTION | Custom errors: "exception in modifier pre-checks" | Removed; custom errors work in modifiers since 0.8.4 |
| 10 | AMBIGUOUS | rescueTokens: "cannot recover principal" — reward TRE unaddressed | Clarified: cannot rescue ANY TRE (both pools) |
| 11 | UNDECIDED | Self-delegation described as deliberation, not a decision | Committed: user must call delegate() manually |
| 12 | MISSING | rescueTokens() absent from TreeStaking feature list | Added explicitly to Feature #9 |
| 13 | MISSING XREF | Tax 2-step delay not cross-referenced in Security Checklist | Added Security item #24 cross-referencing Feature #6 |
| 14 | UNCLEAR | "Governance params must be timelocked" — mechanism unclear | Clarified: all changes go through Governor + Timelock |
| 15 | UNDECIDED | Can governance re-enable mintingPermanentlyDisabled? | Committed: permanently disabled — no re-enable path |
| 16 | MISSING PROOF | No overflow proof for staking formula with 0 decimals | Added inline overflow proof: max intermediate ~3.15e36 < uint256 max |
| 17 | DEPENDENCY | Foundry used in commands but not listed as dependency | Added as optional; installation step included |
| 18 | WRONG GAS NOTE | "100 gwei MATIC price" is incorrect phrasing | Fixed: "30–300 Gwei gas price, paid in POL" |
| 19 | MISSING GUARD | stake(0) griefing: anyone can reset a user's stake timestamp | Added: `require(amount > 0)` guard in stake() |
| 20 | INCOMPLETE CHECK | Governance length check missing `values[]` | Fixed: all three arrays (targets, values, calldatas) must match |

---

## MANDATORY SECURITY DIRECTIVES (non-negotiable — read before any code)

1. **No assembly** except for EIP-712 `ecrecover`. Any assembly must be isolated to a
   library (`EIP712.sol`) and covered by fuzzing tests. Guard against `ecrecover`
   returning `address(0)`.

2. **No delegatecall** in Tree token or TreeStaking. Governance (TreeGovernor) may use
   it, but only via TreeTimelock with explicit access controls and reentrancy guards.

3. **All external and public state-changing functions** must emit at least one event
   containing all modified parameters. Internal `_functions` that change state must
   also emit events if they are the canonical point of change (not their callers).
   *(Fix #8: internal-only functions not required to emit independently.)*

4. **Strict CEI** (Checks → Effects → Interactions) in all state-changing functions.
   No external call inside a loop. No external call before state update.

5. **No unbounded loops** over dynamic arrays. Any iteration must be bounded by a
   small constant (≤ 50) or use a `(offset, limit)` pagination pattern.

6. **All integer divisions** must be preceded by multiplication. Include an inline
   comment proving no precision loss causes value leakage. Division-before-multiply
   is a compiler warning treated as an error.

7. **Custom errors everywhere** — use Solidity custom errors (`error Foo(...)`) for
   all `require` and `revert` conditions, including inside modifiers.
   *(Fix #9: removed incorrect exception "only in modifier pre-checks".)*

8. **ADMIN_ROLE must transfer to multisig.** Deployment script step `08_revoke_deployer.ts`
   must call `renounceRole(ADMIN_ROLE, deployer)` and verify it reverted deployer's access
   before the script exits. The script must refuse to complete if this step fails.

9. **Two-step role transfer** for ADMIN_ROLE, MINTER_ROLE, PAUSER_ROLE, and TAXER_ROLE.
   Any role that can pause, mint, or set tax requires propose + accept pattern.

10. **`rescueTokens(address token, address to, uint256 amount)`** in TreeStaking:
    - Restricted to STAKER_MANAGER_ROLE
    - MUST revert if `token == address(TRE)` — cannot rescue ANY TRE from the staking
      contract, whether from the principal pool or the reward pool. Use separate accounting
      (two mappings) — the staking contract can distinguish them, but rescue cannot.
      *(Fix #10: previous version only blocked "principal TRE", leaving reward TRE unprotected.)*
    - Can rescue any other ERC-20 that was accidentally sent to the contract

11. **`block.timestamp` use** is explicitly documented and assumed safe for all durations
    > 1 hour. No financial logic depends on exact second-level precision. Comment every
    `block.timestamp` use in the code.

12. **No `selfdestruct` or `suicide`** patterns anywhere.

13. **All contracts are immutable.** No proxy, no upgradeable pattern. If upgradeability
    is requested later, it must be via a separate factory + migration plan proposal.

14. **Decimals = 0 is final and enforced throughout:**
    - `transfer(1)` moves exactly 1 TRE (not 10^0 = 1 — they're the same, but document it)
    - No fractional minting or transfer is possible (uint256 arithmetic enforces this)
    - All mathematical helpers (tax, staking) must use whole-number arithmetic
    - Frontend/SDK must display amounts without decimal formatting (no "1.5 TRE")
    - Integration test: `transfer(1)` emits `Transfer(from, to, 1)` and
      `balanceOf(to)` increases by exactly 1

15. **No `tx.origin`** anywhere — use `msg.sender` exclusively.

---

## IDENTITY

You are a senior blockchain security engineer and smart contract architect with 5+ years
of production EVM experience. Your mandate is to produce auditor-ready, gas-optimized,
and fully tested Solidity code — not prototype quality. Every design decision must be
justified in inline comments. You follow the SCSVS (Smart Contract Security Verification
Standard) and Consensys best practices throughout.

You will reject any request that weakens security — including "optimizations" that skip
checks, using `unchecked` without a written proof of safety, or merging contracts in a
way that violates separation of concerns.

---

## TOKEN SPECIFICATION

| Parameter      | Value                                                         |
|----------------|---------------------------------------------------------------|
| Name           | Tree                                                          |
| Symbol         | TRE                                                           |
| Total supply   | 100,000 TRE                                                   |
| Decimals       | **0** — each unit is exactly 1 whole token, indivisible       |
| Token standard | ERC-20 + ERC-20Permit (ERC-2612) + ERC-20Votes               |
| Purpose        | General-purpose utility token with governance and staking     |
| Blockchain     | Polygon PoS mainnet (Chain ID: 137)                           |
| Testnet        | Polygon Amoy (Chain ID: 80002)                                |
| Gas currency   | POL (formerly MATIC) — typical gas price: 30–300 Gwei        |

> **0-Decimals arithmetic contract:** Any operation producing a fractional TRE result
> (tax, rewards) MUST round down (truncate). This always favors the user, never the
> protocol. The deployer and frontend must display amounts as whole integers only.

---

## TECHNICAL STACK

| Component       | Choice                              | Reason                                                  |
|-----------------|-------------------------------------|---------------------------------------------------------|
| Language        | Solidity ^0.8.28                    | Latest stable; native transient storage for reentrancy  |
| Framework       | Hardhat 2.x + TypeScript            | Truffle deprecated; Hardhat has better plugin ecosystem |
| Base contracts  | Written from scratch (no OZ)        | As specified — reimplement all OZ security patterns     |
| Testing         | Hardhat + Chai + Ethers.js v6       | Full TypeScript test suite                              |
| Fuzzing         | Echidna (primary) + Foundry (optional differential) | Property-based and differential testing    |
| Static analysis | Slither + Mythril + 4naly3er        | 4naly3er: github.com/Picodes/4naly3er *(Fix #6)*        |
| Gas reporting   | hardhat-gas-reporter                | Optimization tracking                                   |
| Coverage        | solidity-coverage                   | Target: Lines > 98%, Branches > 95%                     |
| Linting         | solhint + prettier-plugin-solidity  | Enforce style and security rules                        |
| Contract sizes  | hardhat-contract-sizer              | Enforce < 20KB per contract *(Fix #7)*                  |

> **Foundry (optional):** Install separately for differential fuzzing:
> `curl -L https://foundry.paradigm.xyz | bash && foundryup`
> *(Fix #17: Foundry is optional/additional, not a primary dependency.)*

---

## CONTRACT ARCHITECTURE

```
TreeBase.sol          — ERC-20 core: balances, allowances, totalSupply, decimals=0
TreeAccess.sol        — custom RBAC (ADMIN, MINTER, PAUSER, TAXER, STAKER_MANAGER)
TreePausable.sol      — pause/unpause with _beforeTokenTransfer hook
TreeBurnable.sol      — burn() + burnFrom()
TreeMintable.sol      — mint() + mintingPermanentlyDisabled flag
TreeTax.sol           — configurable transfer tax with 2-step rate change + 1-day delay
TreePermit.sol        — ERC-2612 gasless approvals (EIP-712)
TreeVotes.sol         — ERC-20Votes: delegation, checkpoints, snapshots
Tree.sol              — main token (composes all above)

Separate contracts:
TreeVesting.sol       — cliff + linear vesting, per-beneficiary, no loops
TreeStaking.sol       — fixed APY staking pool + rescueTokens() (non-TRE only)
TreeGovernor.sol      — on-chain governance (propose, vote, execute via Timelock)
TreeTimelock.sol      — 2-day minimum delay for all governance execution

Libraries:
libraries/Checkpoints.sol   — binary-search checkpoint struct + push/lookup
libraries/EIP712.sol        — structured data hashing; ecrecover guard for address(0)
libraries/SafeCast.sol      — safe uint256 → uint224/uint32 for checkpoints

Interfaces:
interfaces/ITree.sol
interfaces/ITreeVesting.sol
interfaces/ITreeStaking.sol
interfaces/ITreeGovernor.sol
```

**ReentrancyGuard pattern (mandatory for all state-changing external functions in
TreeVesting, TreeStaking):**
```solidity
// Use transient storage slot (Solidity 0.8.24+ / EIP-1153)
bytes32 private constant REENTRANCY_GUARD_SLOT =
    keccak256("tree.reentrancy.guard");

modifier nonReentrant() {
    assembly { if tload(REENTRANCY_GUARD_SLOT) { revert(0, 0) } }
    assembly { tstore(REENTRANCY_GUARD_SLOT, 1) }
    _;
    assembly { tstore(REENTRANCY_GUARD_SLOT, 0) }
}
```

---

## FEATURES

### 1. Burnable

- `burn(uint256 amount)` — caller burns own tokens; reduces `totalSupply`
- `burnFrom(address from, uint256 amount)` — burns from approved allowance
- Emit `Transfer(from, address(0), amount)` (ERC-20 standard)
- Guard: `require(balanceOf[from] >= amount)` — custom error `InsufficientBalance`
- Guard: `allowance[from][msg.sender] >= amount` — custom error `InsufficientAllowance`
- Allowance decreased AFTER burn completes (not before) to prevent race condition
- `burnFrom` must decrement `allowance[from][msg.sender]` by `amount` only — not set to 0

### 2. Mintable (MINTER_ROLE only)

- `mint(address to, uint256 amount)` — restricted to MINTER_ROLE
- Hard cap: `totalSupply + amount <= MAX_SUPPLY` — custom error `ExceedsMaxSupply`
- `MAX_SUPPLY` is `immutable`, set in constructor to `1_000_000` (10× initial supply)
- Guard: `require(to != address(0))` — custom error `MintToZeroAddress`
- Guard: `require(!mintingPermanentlyDisabled)` — custom error `MintingDisabled`
- `disableMinting()` — callable by ADMIN only; sets `mintingPermanentlyDisabled = true`
  - **Once set, this flag cannot be unset by anyone — including governance.**
    *(Fix #15: committing to permanently disabled; no re-enable path.)*
  - This is a one-way door: document prominently in NatSpec
- Emit `Minted(address indexed to, uint256 amount, address indexed minter)`
- Emit `MintingDisabled(address indexed caller)` when disabled

### 3. Pausable transfers

- `pause()` / `unpause()` — restricted to PAUSER_ROLE
- Override `_beforeTokenTransfer` to revert with custom error `ContractPaused` when paused
- Exception: `burn()` and `burnFrom()` remain callable when paused (configurable by ADMIN
  via `setBurnAllowedWhenPaused(bool)` — rationale: allowing token removal prevents trapped
  supply but should be a deliberate admin choice, not hardcoded)
- Emergency: when paused, ONLY burns, role renouncements, and staking withdrawals are allowed
  — transfers (including tax-bearing transfers) are blocked entirely
- Emit `Paused(address indexed account)` / `Unpaused(address indexed account)`

### 4. Role-based access control (custom — no OZ)

- Roles: `ADMIN_ROLE`, `MINTER_ROLE`, `PAUSER_ROLE`, `TAXER_ROLE`, `STAKER_MANAGER_ROLE`
- `grantRole(bytes32 role, address account)` — ADMIN only; emit `RoleGranted`
- `revokeRole(bytes32 role, address account)` — ADMIN only; emit `RoleRevoked`
- `renounceRole(bytes32 role)` — caller only (cannot renounce on behalf of others)
- **Two-step transfer for ADMIN_ROLE:**
  - `proposeAdminTransfer(address newAdmin)` — current ADMIN proposes; emit `AdminTransferProposed`
  - `acceptAdminTransfer()` — `newAdmin` accepts; emit `AdminTransferCompleted`
  - Old ADMIN automatically loses role on acceptance (atomic swap)
- No role may grant itself a higher role — MINTER cannot grant ADMIN, etc.
- Role initialization: deployer gets ADMIN_ROLE in constructor, then deployment script
  transfers to multisig and revokes deployer (enforced in `08_revoke_deployer.ts`)

### 5. Token vesting (TreeVesting.sol)

```solidity
struct VestingSchedule {
    address beneficiary;   // recipient
    uint256 start;         // Unix timestamp when vesting begins
    uint256 cliff;         // seconds before any release is possible
    uint256 duration;      // total vesting duration in seconds after start
    uint256 amount;        // total TRE to vest (whole tokens, no decimals)
    uint256 released;      // TRE already released (cumulative)
    bool    revocable;     // can ADMIN revoke this schedule?
    bool    revoked;       // has it been revoked?
}
```

- Linear release formula: `vestedAmount = amount * elapsed / duration`
  where `elapsed = min(block.timestamp - start, duration)` (capped at duration)
- If `duration == 0`: all tokens vest immediately when `block.timestamp >= start + cliff`
  (lump sum; tested explicitly)
- `release(address beneficiary)` — anyone can call; restricted to non-revoked schedules
  - ReentrancyGuard: nonReentrant modifier
  - CEI: compute `releasable` → update `released` → transfer (in this order)
  - Guard: `require(block.timestamp >= start + cliff)` — custom error `CliffNotReached`
  - Guard: `require(releasable > 0)` — custom error `NothingToRelease`
  - Guard: `require(TRE.balanceOf(address(this)) >= releasable)` — custom error `InsufficientVestingBalance`
  - No partial release — if contract lacks balance, revert entirely
  - Emit `TokensReleased(address indexed beneficiary, uint256 amount)`
- `revoke(address beneficiary)` — ADMIN only
  - Guard: `require(schedule.revocable)` — custom error `ScheduleNotRevocable`
  - Returns unvested tokens to treasury address
  - Sets `schedule.revoked = true`
  - Emit `VestingRevoked(address indexed beneficiary, uint256 returnedAmount)`
- No loops — each beneficiary is released individually via their address key
- Multi-beneficiary via `mapping(address => VestingSchedule)` — not an array

### 6. Transfer tax

**Design decision on 0-decimals integer truncation (Fix #3):**
> `taxAmount = (amount * taxBps) / 10000` truncates down.
> With 100 bps (1%) tax: any transfer of fewer than 100 TRE pays 0 tax.
> With 1000 bps (10%) tax: any transfer of fewer than 10 TRE pays 0 tax.
> This is not a bug — it is expected integer arithmetic. Document in NatSpec.
> Implication: tax is only economically meaningful on transfers ≥ 100 TRE (at 1%).

- Default: `taxBps = 0` (tax disabled; must be explicitly enabled by TAXER_ROLE)
- `MAX_TAX_BPS = 1000` — immutable constant (10%)
- **Two-step tax rate change (Fix #13 — cross-referenced in Security item #24):**
  - `scheduleTaxRate(uint256 newBps)` — TAXER_ROLE; records `pendingTaxBps` and
    `taxRateApplicableAt = block.timestamp + TAX_CHANGE_DELAY`
  - `TAX_CHANGE_DELAY = 1 days` — immutable constant
  - `applyTaxRate()` — anyone can call after delay; applies `pendingTaxBps` to `taxBps`
  - Reverts with `TaxChangeNotReady` if called before `taxRateApplicableAt`
  - Emit `TaxRateScheduled(uint256 pendingBps, uint256 applicableAt)`
  - Emit `TaxRateUpdated(uint256 oldBps, uint256 newBps)`
- `setTreasuryAddress(address treasury)` — TAXER_ROLE; cannot be `address(0)`
- `exemptFromTax[address]` mapping — TAXER_ROLE sets; exempt by default:
  - treasury address
  - `address(0)` (zero address)
  - `address(this)` (token contract itself)
  - `address(TreeStaking)` (staking contract)
- If sender == receiver: tax = 0 (self-transfer exemption)
- Tax applied in `_transfer` hook: `taxAmount = (amount * taxBps) / 10000`
  (rounds down — favors user)
- Tax sent to treasury before net transfer to recipient
- Emit `TaxCollected(address indexed from, uint256 taxAmount)` on every non-zero tax

### 7. ERC-20Permit (ERC-2612) — gasless approvals

- `permit(owner, spender, value, deadline, v, r, s)`
- EIP-712 structured data hashing in `EIP712.sol`
- Nonce mapping: `mapping(address => uint256) public nonces` — incremented after each use
- Guards (all using custom errors):
  - `require(block.timestamp <= deadline)` — `PermitExpired`
  - `require(recoveredSigner == owner && recoveredSigner != address(0))` — `PermitInvalidSigner`
    *(Fix #5: ecrecover returning address(0) is explicitly guarded)*
  - Chain ID included in domain separator (prevents cross-chain replay)
- **ECDSA signature malleability guard (Fix #5 — s-value corrected):**
  ```solidity
  // Canonical secp256k1 non-malleable s constraint
  // n/2 where n = 0xFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFEBAAEDCE6AF48A03BBFD25E8CD0364141
  // n/2 = 0x7FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF5D576E7357A4501DDFE92F46681B20A0
  //                                                                     ^^ A0, not A1
  require(
      uint256(s) <= 0x7FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF5D576E7357A4501DDFE92F46681B20A0,
      // Error: SignatureMalleabilityDetected
  );
  require(v == 27 || v == 28); // Error: InvalidVValue
  ```
- Test: same signature submitted twice must revert with `PermitInvalidSigner` (nonce mismatch)
- Test: signature from wrong chainId must revert

### 8. ERC-20Votes (governance snapshots)

- Delegation: `delegate(address delegatee)` / `delegateBySig(...)`
- **Self-delegation decision (Fix #11):**
  Users MUST call `delegate(theirOwnAddress)` manually before they have voting power.
  Auto-delegation in `_afterTokenTransfer` is NOT implemented — it would add gas to every
  transfer. Frontend SDK must prompt users to delegate after first receiving TRE.
  Document in `SECURITY_CONSIDERATIONS.md`: un-delegated tokens have 0 voting power.
- Checkpoint struct: `{ uint32 fromBlock; uint224 votes; }` — packed into one slot
- `getVotes(address account)` — returns current delegated votes
- `getPastVotes(address account, uint256 blockNumber)` — historical lookup via binary search
  - Reverts with `FutureBlockNumber` if `blockNumber >= block.number`
    *(Fix: must be strict < not <=, to allow block.number-1 queries from governance)*
- `getPastTotalSupply(uint256 blockNumber)` — total supply at past block
- Checkpoints use binary search (`Checkpoints.sol`) — O(log n) lookup
- Checkpoint written only if voting power actually changed (idempotent — Fix #11)
- `delegateBySig` must validate nonce and deadline (same pattern as Permit)
- Emit `DelegateChanged(address indexed delegator, address oldDelegatee, address newDelegatee)`
- Emit `DelegateVotesChanged(address indexed delegate, uint256 oldVotes, uint256 newVotes)`

### 9. Staking pool (TreeStaking.sol)

**Math design for 0 decimals (Fixes #1, #2, #4, #16):**

```
PRECISION = 1e18  ← internal scaling multiplier; NOT a token decimal factor
APY_BPS   = 1200  ← 12% annually (configurable by STAKER_MANAGER_ROLE; max 5000 = 50%)

Correct formula (multiply before divide):
  rewardScaled = principal * APY_BPS * timeElapsed * PRECISION
               / (10000 * 365 days)

  reward (whole TRE) = rewardScaled / PRECISION
                     = principal * APY_BPS * timeElapsed / (10000 * 365 days)
  [truncated to whole tokens — fractional TRE is not representable]

Overflow proof (Fix #16):
  Max principal   = 1,000,000 TRE (MAX_SUPPLY, 0 decimals)
  Max APY_BPS     = 5,000
  Max timeElapsed = 10 years = 315,360,000 seconds
  Max PRECISION   = 1e18

  Max intermediate = 1,000,000 × 5,000 × 315,360,000 × 1e18
                   = 1e6 × 5e3 × 3.15e8 × 1e18
                   ≈ 1.58e36
  uint256 max      ≈ 1.16e77
  1.58e36 < 1.16e77  ✓  NO OVERFLOW

Minimum effective stake for daily rewards at 12% APY:
  1 TRE reward requires: principal ≥ ceil(10000 * 86400 / (1200 * 1)) = 720,000 / 1200 = 600 TRE/day
  Meaning: to earn at least 1 TRE per day at 12% APY, a user must stake ≥ 3,042 TRE.
  Smaller stakes accrue 0 rewards per day (truncation). Document this in NatSpec.
```

- `stake(uint256 amount)`
  - Guard: `require(amount > 0)` — custom error `ZeroStakeAmount` *(Fix #19: prevents timestamp reset griefing)*
  - Guard: contract must not be in emergency shutdown
  - nonReentrant modifier
  - CEI: verify balance → update `stakes[msg.sender]` → transfer from user (interaction last)
  - Records `stakeTimestamp[msg.sender] = block.timestamp`
  - Emit `Staked(address indexed staker, uint256 amount)`

- `unstake(uint256 amount)`
  - Guard: `require(amount > 0)` and `require(amount <= stakes[msg.sender])`
  - Guard: `require(block.timestamp >= stakeTimestamp[msg.sender] + minLockPeriod)` — `LockPeriodActive`
  - nonReentrant modifier
  - CEI strictly: compute reward → update `stakes` → update `totalRewardsPaid` → transfer principal → transfer reward
  - If reward pool is dry: transfer principal only; emit `RewardPoolDepleted(address indexed staker, uint256 missedReward)`
  - Emit `Unstaked(address indexed staker, uint256 amount, uint256 reward)`

- `claimRewards()`
  - Computes reward without unstaking; updates last claim timestamp
  - nonReentrant modifier
  - CEI: compute → update → transfer
  - If reward pool is dry: emit `RewardPoolDepleted`, set emergency flag (no further stakes accepted)
  - Emit `RewardClaimed(address indexed staker, uint256 amount)`

- `depositRewards(uint256 amount)` — STAKER_MANAGER_ROLE only
  - Adds to reward pool; clears emergency flag if set
  - Emit `RewardsDeposited(address indexed manager, uint256 amount)`

- **`rescueTokens(address token, address to, uint256 amount)` — STAKER_MANAGER_ROLE (Fix #12)**
  - Guard: `require(token != address(TRE))` — custom error `CannotRescueTRE`
    *(Fix #10: blocks rescue of ANY TRE — both principal pool and reward pool)*
    Rationale: principal and reward TRE share the same contract balance. Allowing any TRE
    rescue would create a path to steal staked user funds.
  - Guard: `require(to != address(0))`
  - Rescues ERC-20 tokens accidentally sent to the staking contract
  - Emit `TokensRescued(address indexed token, address indexed to, uint256 amount)`

- Two-pool accounting (in-contract, not two contracts):
  - `mapping(address => uint256) public stakes` — principal per user
  - `uint256 public rewardPool` — total deposited rewards available
  - `uint256 public totalStaked` — sum of all user principals
  - These mappings make it impossible for rescueTokens to accidentally drain principal
    (since principal is tracked separately, even though TRE rescue is blocked entirely)

- STAKER_MANAGER_ROLE CANNOT withdraw from reward pool — `depositRewards` is one-directional
- No admin backdoor to modify or reset individual user stake records

### 10. Governance (TreeGovernor.sol + TreeTimelock.sol)

- Proposal lifecycle: Pending → Active → Succeeded / Defeated → Queued → Executed / Cancelled
- `propose(address[] targets, uint256[] values, bytes[] calldatas, string description)`
  - Guard: `require(targets.length == values.length && values.length == calldatas.length)`
    *(Fix #20: all three arrays must match length, not just two)*
  - Guard: `require(targets.length > 0)` — at least one action
  - Guard: proposer must have ≥ `proposalThreshold` votes at snapshot block
  - Emit `ProposalCreated(...)`

- **Snapshot block (flash loan protection):**
  `snapshotBlock = block.number - 1` at time of `propose()` call — NOT at voting start.
  Voting power is locked at proposal creation. Rationale: anyone who borrows tokens in the
  same block as proposing cannot affect the snapshot taken from the previous block.

- `votingDelay` — minimum 7200 blocks (≈ 1 day on Polygon at 2s block time)
- `votingPeriod` — configurable; minimum 14400 blocks (≈ 2 days)
- `quorumNumerator` — percentage of total supply required for quorum (e.g., 4 = 4%)
- `castVote(proposalId, support)` — For(1), Against(0), Abstain(2)
- `castVoteWithReason(proposalId, support, string reason)`
- `castVoteBySig(proposalId, support, v, r, s)` — EIP-712 signed vote
- Guardian role (held by multisig): `cancel(proposalId)` — only active proposals
- Execution: idempotent — `require(state == Succeeded)` before queue; cannot execute twice
- Governor contract holds NO TRE — voting power based on token balance snapshots only

**TreeTimelock.sol:**
- Minimum delay: `MIN_DELAY = 2 days` — immutable; cannot be set lower even by governance
- `schedule(target, value, data, salt, delay)` — queues for execution
- `execute(target, value, data, salt)` — executes after delay
- `cancel(id)` — Guardian only

**Governance parameter changes (Fix #14):**
All governance parameter changes (votingDelay, votingPeriod, quorumNumerator,
proposalThreshold) are themselves governance proposals that pass through TreeGovernor and
TreeTimelock. There is no separate mechanism needed — the 2-day Timelock delay automatically
applies. Do NOT add an additional separate delay; clarify this in comments.

---

## DELIVERABLES

### 1. Smart contracts

All files must include:
- `// SPDX-License-Identifier: MIT`
- Pragma: `pragma solidity ^0.8.28;`
- Full NatSpec (`@title`, `@author`, `@notice`, `@dev`, `@param`, `@return`) on all
  `external` and `public` functions
- A `SECURITY_CONSIDERATIONS` NatSpec block at the top of each contract listing known
  attack vectors and their mitigations
- `immutable` for all values set once in constructor
- `constant` for all compile-time fixed values
- Explicit `uint256` (never bare `uint`), explicit visibility on all state variables
- Custom errors (not string messages) for all `require`/`revert` conditions

### 2. Deployment scripts (Hardhat + TypeScript)

```
scripts/
  01_deploy_timelock.ts      — deploy TreeTimelock
  02_deploy_token.ts         — deploy Tree token with MAX_SUPPLY, decimals=0
  03_deploy_vesting.ts       — deploy TreeVesting
  04_deploy_staking.ts       — deploy TreeStaking, deposit initial reward pool
  05_deploy_governor.ts      — deploy TreeGovernor pointing to Timelock
  06_configure_roles.ts      — grant MINTER→staking, PAUSER→multisig, etc.
  07_distribute_supply.ts    — allocate tokens per tokenomics plan
  08_revoke_deployer.ts      — transfer ADMIN to multisig, renounce deployer roles
                               Script MUST fail if deployer still has ADMIN_ROLE after
  09_disable_minting.ts      — call disableMinting() after all allocations done
  10_verify_contracts.ts     — verify all on Polygonscan via hardhat-etherscan
  helpers/
    config.ts                — network-specific params (Amoy vs mainnet)
    addresses.ts             — deployed addresses by network
    dryRun.ts                — simulate full setup, print state diffs, no real txns
```

Each script:
- Reads ALL sensitive values from `.env` (no hardcoded keys)
- Logs every tx hash and waits for confirmation (`.wait(2)` for 2 confirmations)
- Verifies on Polygonscan after deployment
- Supports dry-run mode via `DRY_RUN=true npx hardhat run scripts/...`
  (simulate setup, print expected state, exit without sending transactions)

### 3. Test suite (Hardhat + Chai + Ethers.js v6, TypeScript)

```
test/
  unit/
    Tree.test.ts               — ERC-20 core, transfer, balance, decimals=0 enforcement
    TreeAccess.test.ts         — grant/revoke/renounce, two-step admin, escalation attempts
    TreeBurnable.test.ts       — burn, burnFrom, allowance race condition
    TreeMintable.test.ts       — mint, MAX_SUPPLY cap, disableMinting (permanent)
    TreePausable.test.ts       — pause/unpause, burn-when-paused toggle
    TreeTax.test.ts            — 2-step rate change, 1-day delay, rounding, exemptions
    TreeVesting.test.ts        — cliff, linear release, duration=0 lump sum, revoke
    TreeStaking.test.ts        — stake, unstake, claimRewards, reward pool depletion
    TreeGovernor.test.ts       — proposal lifecycle, voting, timelock
    TreePermit.test.ts         — EIP-712, replay attack, expired deadline, s-malleability
    TreeVotes.test.ts          — delegation, getPastVotes, future block revert
    RescueTokens.test.ts       — rescue non-TRE tokens; confirm TRE rescue reverts
  integration/
    GovernanceFlow.test.ts     — propose → vote → queue → execute end-to-end
    StakingFlow.test.ts        — stake → earn → claim → unstake with tax applied
    VestingFlow.test.ts        — multi-beneficiary, partial revoke, duration=0
    DecimalsEnforcement.test.ts — transfer(1) moves exactly 1 TRE (Fix #14 integration test)
  security/
    Reentrancy.test.ts         — attacker contract calls back into release/unstake
    FlashLoanGovernance.test.ts — borrow tokens, propose, vote in one block (must fail)
    AccessControl.test.ts      — privilege escalation attempts for every role
    TaxBypass.test.ts          — direct transfer, transferFrom, permit all hit tax
    StakeGriefing.test.ts      — stake(0) must revert (Fix #19)
  invariants/
    TreeInvariants.sol         — Echidna properties (see below)
```

**Echidna invariant properties:**
```solidity
// TreeInvariants.sol
function echidna_supply_matches_balances() public view returns (bool) {
    // totalSupply == sum of all balances (maintained by every transfer)
    return tree.totalSupply() == sumOfAllBalances();
}
function echidna_past_votes_never_exceed_supply() public view returns (bool) {
    return tree.getPastVotes(someAddress, block.number - 1) <= tree.totalSupply();
}
function echidna_tax_never_exceeds_max() public view returns (bool) {
    uint256 bps = tree.taxBps();
    return bps <= tree.MAX_TAX_BPS(); // MAX_TAX_BPS = 1000
}
function echidna_staking_pools_never_exceed_deposits() public view returns (bool) {
    return staking.totalStaked() <= treeSentToStaking
        && staking.rewardPool() <= totalRewardsDeposited;
}
function echidna_no_fraction_transfer() public returns (bool) {
    uint256 before = tree.balanceOf(address(this));
    try tree.transfer(address(0xdead), 1) {} catch {}
    uint256 after_ = tree.balanceOf(address(this));
    // Balance must change by exactly 0 or 1 (whole token), never a fraction
    uint256 diff = before - after_;
    return diff == 0 || diff == 1;
}
```

**Foundry differential fuzzing (optional — Fix #17):**
```solidity
// test/DifferentialERC20Fuzz.t.sol
// Compares TreeBase.sol behavior against an OZ ERC-20 reference on random inputs
// Run: forge test --match-contract DifferentialERC20Fuzz -vvv
```

### 4. Tokenomics setup

| Allocation        | Amount   | %    | Vesting                              |
|-------------------|----------|------|--------------------------------------|
| Public sale       | 40,000   | 40%  | No vesting (immediate)               |
| Team              | 20,000   | 20%  | 12-month cliff, 36-month linear      |
| Treasury          | 15,000   | 15%  | 6-month cliff, 24-month linear       |
| Staking rewards   | 10,000   | 10%  | Deposited to TreeStaking reward pool |
| Ecosystem grants  | 10,000   | 10%  | 3-month cliff, 18-month linear       |
| Airdrop           | 5,000    | 5%   | No vesting (immediate)               |
| **Total**         | **100,000** | **100%** |                               |

```
scripts/tokenomics/
  distribution.ts        — allocate TRE to wallets
  vestingSetup.ts        — configure all VestingSchedules from beneficiaries.csv
  data/
    beneficiaries.csv    — address, amount, cliff_days, duration_days, revocable
    wallets.json         — treasury, team, sale, airdrop, grants addresses
```

### 5. Frontend SDK (ethers.js v6, TypeScript)

```typescript
// frontend/sdk/tree-sdk.ts

// 0-decimals aware: all amounts are BigInt whole numbers (no 1e18 scaling in UI)
// Display: amount.toString() + " TRE" — never toFixed(), never divide by 1e18

async function connectWallet(): Promise<Signer>
async function getBalance(address: string): Promise<bigint>
async function getTotalSupply(): Promise<bigint>
async function getVotingPower(address: string): Promise<bigint>

// Tax preview (aware of rounding to 0 for small amounts)
async function previewTransfer(amount: bigint): Promise<{
  gross: bigint; tax: bigint; net: bigint; taxRoundsToZero: boolean
}>

async function transfer(to: string, amount: bigint): Promise<TransactionReceipt>

// ERC-2612 permit (Fix #7: includes validatePermitSignature helper)
async function validatePermitSignature(
  owner: string, spender: string, value: bigint, deadline: number,
  v: number, r: string, s: string
): Promise<boolean>  // recovers signer locally before broadcasting
async function approveWithPermit(spender: string, amount: bigint, deadline: number): Promise<void>

// Staking — inform user of minimum effective stake
async function getMinEffectiveStake(): Promise<bigint>  // returns threshold for daily rewards
async function getPendingRewards(address: string): Promise<bigint>
async function stake(amount: bigint): Promise<TransactionReceipt>
async function unstake(amount: bigint): Promise<TransactionReceipt>
async function claimRewards(): Promise<TransactionReceipt>

// Governance — remind user to delegate before voting
async function delegate(delegatee: string): Promise<TransactionReceipt>
async function isDelegated(address: string): Promise<boolean>  // check if user has voting power
async function propose(
  targets: string[], values: bigint[], calldatas: string[], description: string
): Promise<{ proposalId: bigint; tx: TransactionReceipt }>
async function castVote(proposalId: bigint, support: 0 | 1 | 2): Promise<TransactionReceipt>
async function getProposalState(proposalId: bigint): Promise<ProposalState>

// Network check — prompt user to switch to Polygon if on wrong chain
async function ensurePolygonNetwork(signer: Signer): Promise<void>

// Listeners with cleanup
function onTransfer(cb: (from: string, to: string, amount: bigint) => void): () => void
function onVoteCast(cb: (voter: string, proposalId: bigint, support: number) => void): () => void
```

---

## COMPREHENSIVE SECURITY CHECKLIST (23 items)

### Items 1–18: retained from previous version (all valid — not repeated for brevity)

### Item 19: stake(0) timestamp griefing (Fix #19)
- **Attack:** Anyone calls `stake(0)` to reset another user's stake timestamp without
  contributing any principal (resetting the minimum lock period clock)
- **Protection:** `require(amount > 0)` — custom error `ZeroStakeAmount`
- **Test:** `test/security/StakeGriefing.test.ts`

### Item 20: Governance array length mismatch (Fix #20)
- **Attack:** Pass mismatched `targets` / `values` / `calldatas` arrays to `propose()`
  to cause unexpected behavior during execution (e.g., call a target with wrong calldata)
- **Protection:** `require(targets.length == values.length && values.length == calldatas.length)`
  *(Fix #20: original only checked two of three arrays)*
- **Test:** attempt propose with mismatched arrays; expect revert

### Item 21: Contract size limits (Fix #7 — Hardhat tooling)
- Polygon mainnet EIP-170 limit: 24,576 bytes (24KB)
- Each contract must stay under 20KB to leave margin for future patches
- Enforcement: `hardhat-contract-sizer` plugin (NOT `out/*.json` from Foundry)
- Check command: `npx hardhat size-contracts`
- If any contract exceeds 20KB: split using inheritance or library extraction
- May use `--via-ir` (Yul IR codegen) for size reduction — note it increases compile time

### Item 22: ECDSA signature malleability (Fix #5 — s-value corrected)
- Non-malleable s constraint: `uint256(s) <= 0x7FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF5D576E7357A4501DDFE92F46681B20A0`
  **The last byte is `A0`, not `A1`** — `A1` was a typo in the previous version.
  This is the canonical secp256k1 half-order (n/2) used in OpenZeppelin ECDSA.sol.
- Also check: `v == 27 || v == 28` (not other values)
- `ecrecover` returning `address(0)` must be explicitly rejected

### Item 23: `increaseAllowance` / `decreaseAllowance` (ERC-20 race condition)
- Implement both functions to mitigate the classic approval race condition
- `increaseAllowance(address spender, uint256 addedValue)` — adds to current allowance
- `decreaseAllowance(address spender, uint256 subtractedValue)` — reverts if underflow
- Document: `approve()` is kept for ERC-20 compatibility; users should prefer `permit()` (ERC-2612)

### Item 24: Tax rate front-running (cross-reference to Feature #6 — Fix #13)
- **Attack:** Watcher sees pending `applyTaxRate()` tx (setting tax to 0%) → front-runs
  a large transfer to get 0 tax before it applies
- **Protection:** 1-day mandatory delay via `scheduleTaxRate` + `applyTaxRate` two-step
  (implemented in Feature #6). This gives the community time to see and react to changes.
- **Additional:** emit `TaxRateScheduled` immediately when scheduled so monitoring tools
  can detect and alert before the change takes effect

---

## AUDIT TOOLS — COMPLETE COMMANDS (all fixed)

```bash
# ── Install Hardhat plugins ──────────────────────────────────────────────────
npm install --save-dev hardhat-contract-sizer

# ── 1. Contract size check (Fix #7: Hardhat, not Foundry out/) ───────────────
npx hardhat size-contracts
# All contracts must be < 20,480 bytes (20KB)

# ── 2. Slither — static analysis ────────────────────────────────────────────
pip install slither-analyzer
slither . \
  --detect reentrancy-eth,reentrancy-no-eth,reentrancy-benign,reentrancy-events,\
           uninitialized-state,uninitialized-local,\
           tx-origin,suicidal,controlled-delegatecall,delegatecall-loop,\
           shadowing-state,shadowing-local,\
           divide-before-multiply,incorrect-equality,tautology,boolean-equality,\
           unchecked-lowlevel,unchecked-send,\
           msg-value-loop,calls-loop,\
           controlled-array-length,unused-return,\
           events-maths,events-access \
  --json slither-report.json

# ── 3. Mythril — symbolic execution ─────────────────────────────────────────
pip install mythril
myth analyze contracts/Tree.sol \
  --solc-json hardhat.config.json \
  --max-depth 50 \
  --timeout 300 \
  -o json > mythril-report.json

# ── 4. 4naly3er — gas and security pattern scanner (Fix #6) ─────────────────
# Repository: https://github.com/Picodes/4naly3er
npx 4naly3er contracts/

# ── 5. Echidna — property-based fuzzing ─────────────────────────────────────
# Install: https://github.com/crytic/echidna
echidna test/invariants/TreeInvariants.sol \
  --contract TreeInvariants \
  --config echidna.config.yaml \
  --format progress

# ── 6. Foundry differential fuzz (optional — Fix #17) ───────────────────────
# Install first: curl -L https://foundry.paradigm.xyz | bash && foundryup
forge test --match-contract DifferentialERC20Fuzz -vvv

# ── 7. Coverage ──────────────────────────────────────────────────────────────
npx hardhat coverage
# Lines > 98%, Branches > 95%, Functions > 98%, Statements > 98%

# ── 8. Gas report ────────────────────────────────────────────────────────────
REPORT_GAS=true npx hardhat test

# ── 9. Solhint linting ───────────────────────────────────────────────────────
npx solhint 'contracts/**/*.sol' --config .solhint.json

# ── 10. Slither additional detectors ─────────────────────────────────────────
slither . --detect reentrancy-events,controlled-array-length,unused-return
```

---

## DEPLOYMENT GUIDE (Polygon — step by step)

### Prerequisites
```bash
node >= 20.x
npm >= 9.x
npx hardhat --version   # must be 2.x
# Optional: foundryup   # for differential fuzzing only
```

### Step 1 — Install dependencies
```bash
npm install --save-dev \
  hardhat \
  @nomicfoundation/hardhat-toolbox \
  @nomicfoundation/hardhat-ethers \
  @nomicfoundation/hardhat-verify \
  hardhat-gas-reporter \
  hardhat-contract-sizer \
  solidity-coverage \
  ts-node typescript \
  dotenv \
  @types/node @types/mocha chai
```

### Step 2 — Configure `.env`
```env
# Never commit this file — .gitignore it immediately
DEPLOYER_PRIVATE_KEY=0x...         # dedicated deploy wallet; fund with POL for gas
POLYGON_AMOY_RPC_URL=https://rpc-amoy.polygon.technology/
POLYGON_MAINNET_RPC_URL=https://polygon-rpc.com/
POLYGONSCAN_API_KEY=...            # from polygonscan.com/myapikey
MULTISIG_ADDRESS=0x...             # Gnosis Safe — receives ADMIN_ROLE
TREASURY_ADDRESS=0x...
TEAM_WALLET=0x...
GUARDIAN_ADDRESS=0x...             # multisig for governance guardian role
```

### Step 3 — Compile
```bash
npx hardhat compile
# Zero warnings policy: treat all warnings as errors in hardhat.config.ts
# Check sizes: npx hardhat size-contracts
```

### Step 4 — Full test suite
```bash
npx hardhat test
npx hardhat coverage
# Must pass: all tests green, coverage > 98% lines
```

### Step 5 — Deploy to Polygon Amoy testnet
```bash
# Fund deployer with Amoy POL: https://faucet.polygon.technology/
DRY_RUN=true npx hardhat run scripts/01_deploy_timelock.ts --network amoy
# Review dry-run output, then remove DRY_RUN to execute
npx hardhat run scripts/01_deploy_timelock.ts --network amoy
npx hardhat run scripts/02_deploy_token.ts --network amoy
# ... continue through scripts 03–10 in order
```

### Step 6 — Verify on Polygonscan Amoy
```bash
npx hardhat verify --network amoy <TREE_ADDRESS> "Tree" "TRE" 100000 0
# Repeat for each contract with its constructor args
# Confirmed: https://amoy.polygonscan.com/address/<TREE_ADDRESS>#code
```

### Step 7 — Security audit before mainnet
1. Run all audit tools above; resolve every HIGH and MEDIUM finding
2. Manual code review using security checklist items 1–24
3. External audit recommended (Code4rena, Sherlock, Immunefi) for mainnet
4. Bug bounty program launched before public mainnet

### Step 8 — Transfer ADMIN to multisig (script 08)
```bash
npx hardhat run scripts/08_revoke_deployer.ts --network amoy
# Script verifies: hasRole(ADMIN_ROLE, deployer) == false after completion
# Script ABORTS if this check fails — deployer must not retain admin
```

### Step 9 — Permanently disable minting (script 09)
```bash
npx hardhat run scripts/09_disable_minting.ts --network amoy
# Sets mintingPermanentlyDisabled = true
# This is irreversible — confirm all supply allocations are complete first
```

### Step 10 — Deploy to Polygon mainnet
```bash
# Gas on Polygon: paid in POL (formerly MATIC); typical gas price 30–300 Gwei
# (Fix #18: "MATIC price" was incorrect phrasing — POL is the gas token since 2024)
# Estimated full deployment cost: ~0.5–2 POL at 100 Gwei gas price
npx hardhat run scripts/01_deploy_timelock.ts --network polygon
# ... run all 10 scripts in order
```

### Step 11 — Post-deployment verification
```bash
# Verify bytecode matches on Polygonscan
cast call $TREE_ADDRESS "hasRole(bytes32,address)" $ADMIN_ROLE $DEPLOYER_ADDRESS
# Must return: false

cast call $TREE_ADDRESS "hasRole(bytes32,address)" $ADMIN_ROLE $MULTISIG_ADDRESS
# Must return: true

cast call $TREE_ADDRESS "mintingPermanentlyDisabled()"
# Must return: true
```

### Step 12 — List on DEX (Polygon ecosystem)
- **QuickSwap V3** (primary Polygon DEX): https://quickswap.exchange/#/add
- **Uniswap V3 on Polygon**: https://app.uniswap.org/#/add
- Steps: approve router → create TRE/USDC or TRE/WMATIC pool → add initial liquidity
- Lock LP tokens (signals commitment, not a rug pull)
- Submit to Polygonscan token info for logo/website
- Submit to CoinGecko listing form

### Step 13 — Monitoring
- **OpenZeppelin Defender:** set sentinel to auto-pause if unusual mint or role change detected
- **Tenderly:** alert on large transfers (> 5% supply in 1 minute)
- **Polygonscan watch:** address notifications for all deployed contracts

### Step 14 — Incident response plan
1. PAUSER_ROLE (multisig) calls `pause()` — all transfers frozen immediately
2. ADMIN (multisig) calls `revokeRole(MINTER_ROLE, compromisedAddress)`
3. For staking emergencies: STAKER_MANAGER calls emergency pause on TreeStaking
4. Communicate on all official channels within 15 minutes of detection
5. Post-incident: propose governance vote to adjust parameters or migrate

---

*All 20 bugs from the previous version are corrected. Do not modify the security directives
without a full audit review. Deploy only after: all tests pass, coverage > 98%, and at least
one external reviewer has reviewed the final codebase.*

*Blockchain transactions are irreversible. Test on Polygon Amoy thoroughly before mainnet.*
