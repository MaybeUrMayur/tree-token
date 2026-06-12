// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "./TreeAccess.sol";

interface IERC20 {
    function transfer(address to, uint256 amount) external returns (bool);
    function balanceOf(address account) external view returns (uint256);
}

/**
 * @title TreeVesting
 * @author Tree Protocol
 * @notice Token vesting with cliff and linear release.
 *
 * SECURITY_CONSIDERATIONS
 * - ReentrancyGuard via transient storage.
 * - No loops over beneficiaries (O(1) mapping lookups).
 */
contract TreeVesting is TreeAccess {
    uint256 private constant REENTRANCY_GUARD_SLOT = 1;

    IERC20 public immutable token;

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

    mapping(address => VestingSchedule) public schedules;

    address public immutable treasury;

    // Custom errors
    error ReentrancyAttempted();
    error ScheduleAlreadyExists();
    error ScheduleDoesNotExist();
    error ScheduleNotRevocable();
    error ScheduleRevoked();
    error CliffNotReached();
    error NothingToRelease();
    error InsufficientVestingBalance(uint256 required, uint256 available);

    // Events
    event ScheduleCreated(address indexed beneficiary, uint256 amount, uint256 start, uint256 cliff, uint256 duration, bool revocable);
    event TokensReleased(address indexed beneficiary, uint256 amount);
    event VestingRevoked(address indexed beneficiary, uint256 returnedAmount);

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

    constructor(address _token, address _treasury) {
        token = IERC20(_token);
        treasury = _treasury;
    }

    /**
     * @notice Create a new vesting schedule.
     * @dev Restricted to ADMIN_ROLE.
     */
    function createSchedule(
        address beneficiary,
        uint256 start,
        uint256 cliff,
        uint256 duration,
        uint256 amount,
        bool revocable
    ) public onlyRole(ADMIN_ROLE) {
        if (schedules[beneficiary].beneficiary != address(0)) revert ScheduleAlreadyExists();

        schedules[beneficiary] = VestingSchedule({
            beneficiary: beneficiary,
            start: start,
            cliff: cliff,
            duration: duration,
            amount: amount,
            released: 0,
            revocable: revocable,
            revoked: false
        });

        emit ScheduleCreated(beneficiary, amount, start, cliff, duration, revocable);
    }

    /**
     * @notice Release vested tokens.
     * @dev Anyone can call.
     */
    function release(address beneficiary) public nonReentrant {
        VestingSchedule storage schedule = schedules[beneficiary];
        if (schedule.beneficiary == address(0)) revert ScheduleDoesNotExist();
        if (schedule.revoked) revert ScheduleRevoked();

        if (block.timestamp < schedule.start + schedule.cliff) revert CliffNotReached();

        uint256 releasable = _computeReleasableAmount(schedule);
        if (releasable == 0) revert NothingToRelease();

        uint256 currentBalance = token.balanceOf(address(this));
        if (currentBalance < releasable) revert InsufficientVestingBalance(releasable, currentBalance);

        // CEI
        schedule.released += releasable;
        emit TokensReleased(beneficiary, releasable);
        
        bool success = token.transfer(beneficiary, releasable);
        require(success, "Transfer failed"); // Shouldn't happen with our token, but standard practice
    }

    /**
     * @notice Revokes a schedule.
     * @dev Restricted to ADMIN_ROLE.
     */
    function revoke(address beneficiary) public onlyRole(ADMIN_ROLE) {
        VestingSchedule storage schedule = schedules[beneficiary];
        if (schedule.beneficiary == address(0)) revert ScheduleDoesNotExist();
        if (!schedule.revocable) revert ScheduleNotRevocable();
        if (schedule.revoked) revert ScheduleRevoked();

        uint256 unreleased = schedule.amount - schedule.released;
        schedule.revoked = true;

        emit VestingRevoked(beneficiary, unreleased);

        if (unreleased > 0) {
            bool success = token.transfer(treasury, unreleased);
            require(success, "Transfer failed");
        }
    }

    function _computeReleasableAmount(VestingSchedule memory schedule) internal view returns (uint256) {
        if (block.timestamp < schedule.start + schedule.cliff) {
            return 0;
        } else if (schedule.duration == 0 || block.timestamp >= schedule.start + schedule.duration) {
            return schedule.amount - schedule.released;
        } else {
            uint256 elapsed = block.timestamp - schedule.start;
            uint256 vestedAmount = (schedule.amount * elapsed) / schedule.duration;
            return vestedAmount - schedule.released;
        }
    }
}
