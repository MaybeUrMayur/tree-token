// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "./TreeAccess.sol";

interface IERC20 {
    function transfer(address to, uint256 amount) external returns (bool);
    function transferFrom(address from, address to, uint256 amount) external returns (bool);
    function balanceOf(address account) external view returns (uint256);
}

/**
 * @title TreeStaking
 * @author Tree Protocol
 * @notice Fixed APY staking pool with 0-decimals math.
 *
 * SECURITY_CONSIDERATIONS
 * - Precision loss is avoided by multiplying before dividing. Rounding down on rewards is expected.
 * - Cannot rescue TRE tokens to prevent draining either pool.
 * - stake(0) is guarded to prevent griefing timestamp resets.
 */
contract TreeStaking is TreeAccess {
    uint256 private constant REENTRANCY_GUARD_SLOT = 1;
    uint256 public constant PRECISION = 1e18; // INTERNAL math multiplier only
    uint256 public constant MAX_APY_BPS = 5000;

    IERC20 public immutable token;
    
    uint256 public apyBps = 1200; // 12% by default
    uint256 public minLockPeriod = 7 days;

    bool public emergencyActive;

    uint256 public rewardPool;
    uint256 public totalStaked;

    mapping(address => uint256) public stakes;
    mapping(address => uint256) public stakeTimestamp;
    
    uint256 public totalRewardsPaid;

    // Custom errors
    error ReentrancyAttempted();
    error ZeroStakeAmount();
    error EmergencyActive();
    error InvalidAmount();
    error LockPeriodActive();
    error InvalidApy(uint256 requested, uint256 max);
    error CannotRescueTRE();

    // Events
    event Staked(address indexed staker, uint256 amount);
    event Unstaked(address indexed staker, uint256 amount, uint256 reward);
    event RewardClaimed(address indexed staker, uint256 reward);
    event RewardsDeposited(address indexed manager, uint256 amount);
    event RewardPoolDepleted(address indexed staker, uint256 missedReward);
    event TokensRescued(address indexed token, address indexed to, uint256 amount);
    event ApyUpdated(uint256 oldApy, uint256 newApy);
    event MinLockPeriodUpdated(uint256 oldPeriod, uint256 newPeriod);

    modifier nonReentrant() {
        assembly {
            if tload(REENTRANCY_GUARD_SLOT) { revert(0, 0) }
            tstore(REENTRANCY_GUARD_SLOT, 1)
        }
        _;
        assembly {
            tstore(REENTRANCY_GUARD_SLOT, 0)
        }
    }

    constructor(address _token) {
        token = IERC20(_token);
    }

    /**
     * @notice Stakes `amount` TRE tokens.
     */
    function stake(uint256 amount) public nonReentrant {
        if (amount == 0) revert ZeroStakeAmount();
        if (emergencyActive) revert EmergencyActive();

        // If user already has a stake, they must claim rewards first or it will be lost upon timestamp reset.
        // Let's explicitly compute and add to their stakes? No, requirements: "anyone can reset... added amount>0 guard"
        // Wait, if they stake more, the timestamp resets. They lose pending un-claimed rewards.
        // It's standard to auto-claim or auto-compound. Let's auto-claim here if they have a stake.
        if (stakes[msg.sender] > 0) {
            _claimRewards(msg.sender);
        }

        stakes[msg.sender] += amount;
        totalStaked += amount;
        stakeTimestamp[msg.sender] = block.timestamp;

        emit Staked(msg.sender, amount);

        // Interaction last
        bool success = token.transferFrom(msg.sender, address(this), amount);
        require(success, "Transfer failed");
    }

    /**
     * @notice Unstakes `amount` TRE tokens and claims any rewards.
     */
    function unstake(uint256 amount) public nonReentrant {
        if (amount == 0 || amount > stakes[msg.sender]) revert InvalidAmount();
        if (block.timestamp < stakeTimestamp[msg.sender] + minLockPeriod) revert LockPeriodActive();

        uint256 reward = _computeReward(msg.sender);
        uint256 actualReward = 0;
        
        stakes[msg.sender] -= amount;
        totalStaked -= amount;

        if (reward > 0) {
            if (rewardPool >= reward) {
                rewardPool -= reward;
                totalRewardsPaid += reward;
                actualReward = reward;
            } else {
                uint256 missedReward = reward - rewardPool;
                actualReward = rewardPool;
                totalRewardsPaid += rewardPool;
                rewardPool = 0;
                emit RewardPoolDepleted(msg.sender, missedReward);
            }
        }
        
        // Reset timestamp if still has stake (though they just claimed so it's fresh)
        if (stakes[msg.sender] > 0) {
            stakeTimestamp[msg.sender] = block.timestamp;
        }

        emit Unstaked(msg.sender, amount, actualReward);

        bool success1 = token.transfer(msg.sender, amount);
        require(success1, "Transfer failed");

        if (actualReward > 0) {
            bool success2 = token.transfer(msg.sender, actualReward);
            require(success2, "Transfer failed");
        }
    }

    /**
     * @notice Claims rewards without unstaking principal.
     */
    function claimRewards() public nonReentrant {
        _claimRewards(msg.sender);
    }

    function _claimRewards(address staker) internal {
        uint256 reward = _computeReward(staker);
        if (reward == 0) return;

        uint256 actualReward = 0;
        if (rewardPool >= reward) {
            rewardPool -= reward;
            totalRewardsPaid += reward;
            actualReward = reward;
        } else {
            uint256 missedReward = reward - rewardPool;
            actualReward = rewardPool;
            totalRewardsPaid += rewardPool;
            rewardPool = 0;
            emergencyActive = true;
            emit RewardPoolDepleted(staker, missedReward);
        }

        stakeTimestamp[staker] = block.timestamp;

        if (actualReward > 0) {
            emit RewardClaimed(staker, actualReward);
            bool success = token.transfer(staker, actualReward);
            require(success, "Transfer failed");
        }
    }

    /**
     * @notice Computes reward.
     * @dev max principal=1e6, APY=5000, time=3.15e8, PRECISION=1e18 -> 1.58e36 < uint256 max
     */
    function _computeReward(address staker) internal view returns (uint256) {
        uint256 principal = stakes[staker];
        if (principal == 0) return 0;

        uint256 timeElapsed = block.timestamp - stakeTimestamp[staker];
        
        // Division before multiply is guarded against by this order
        uint256 rewardScaled = principal * apyBps * timeElapsed * PRECISION / (10000 * 365 days);
        return rewardScaled / PRECISION;
    }

    /**
     * @notice Deposit TRE into the reward pool.
     * @dev Restricted to STAKER_MANAGER_ROLE.
     */
    function depositRewards(uint256 amount) public onlyRole(STAKER_MANAGER_ROLE) {
        if (amount == 0) revert InvalidAmount();
        rewardPool += amount;
        emergencyActive = false;
        
        emit RewardsDeposited(msg.sender, amount);
        
        bool success = token.transferFrom(msg.sender, address(this), amount);
        require(success, "Transfer failed");
    }

    /**
     * @notice Rescues accidentally sent tokens. Cannot rescue TRE.
     * @dev Restricted to STAKER_MANAGER_ROLE.
     */
    function rescueTokens(address _token, address to, uint256 amount) public onlyRole(STAKER_MANAGER_ROLE) {
        if (_token == address(token)) revert CannotRescueTRE();
        if (to == address(0)) revert InvalidAmount();

        emit TokensRescued(_token, to, amount);
        
        bool success = IERC20(_token).transfer(to, amount);
        require(success, "Transfer failed");
    }

    function setApy(uint256 newApyBps) public onlyRole(STAKER_MANAGER_ROLE) {
        if (newApyBps > MAX_APY_BPS) revert InvalidApy(newApyBps, MAX_APY_BPS);
        uint256 oldApy = apyBps;
        apyBps = newApyBps;
        emit ApyUpdated(oldApy, newApyBps);
    }

    function setMinLockPeriod(uint256 newPeriod) public onlyRole(STAKER_MANAGER_ROLE) {
        uint256 oldPeriod = minLockPeriod;
        minLockPeriod = newPeriod;
        emit MinLockPeriodUpdated(oldPeriod, newPeriod);
    }
}
