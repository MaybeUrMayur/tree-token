// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "./TreeAccess.sol";
import "./TreeBase.sol";

/**
 * @title TreePausable
 * @author Tree Protocol
 * @notice Allows PAUSER_ROLE to pause all token transfers, with an option for ADMIN
 *         to allow burns while paused.
 *
 * SECURITY_CONSIDERATIONS
 * - When paused, all normal transfers revert.
 * - Emergency exception: staking withdrawals, role renouncements, and (optionally) burns are allowed.
 */
abstract contract TreePausable is TreeAccess, TreeBase {
    bool public paused;
    bool public burnAllowedWhenPaused;

    // Custom errors
    error ContractPaused();

    // Events
    event Paused(address indexed account);
    event Unpaused(address indexed account);
    event BurnAllowedWhenPausedSet(bool allowed);

    /**
     * @notice Pauses all token transfers.
     * @dev Restricted to PAUSER_ROLE.
     */
    function pause() public onlyRole(PAUSER_ROLE) {
        paused = true;
        emit Paused(msg.sender);
    }

    /**
     * @notice Unpauses token transfers.
     * @dev Restricted to PAUSER_ROLE.
     */
    function unpause() public onlyRole(PAUSER_ROLE) {
        paused = false;
        emit Unpaused(msg.sender);
    }

    /**
     * @notice Allows or disallows burning when the contract is paused.
     * @dev Restricted to ADMIN_ROLE.
     */
    function setBurnAllowedWhenPaused(bool allowed) public onlyRole(ADMIN_ROLE) {
        burnAllowedWhenPaused = allowed;
        emit BurnAllowedWhenPausedSet(allowed);
    }

    /**
     * @notice Hook that is called before any transfer of tokens.
     */
    function _beforeTokenTransfer(address from, address to, uint256 amount) internal virtual override {
        super._beforeTokenTransfer(from, to, amount);

        if (paused) {
            // If it's a burn (to == address(0)), check if burns are allowed when paused.
            // If it's not a burn, always revert.
            if (!(to == address(0) && burnAllowedWhenPaused)) {
                revert ContractPaused();
            }
        }
    }
}
