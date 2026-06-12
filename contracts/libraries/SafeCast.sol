// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

/**
 * @title SafeCast
 * @author Tree Protocol
 * @notice Safe casting library for TreeVotes.
 */
library SafeCast {
    error SafeCastOverflow();

    function toUint224(uint256 value) internal pure returns (uint224) {
        if (value > type(uint224).max) {
            revert SafeCastOverflow();
        }
        return uint224(value);
    }

    function toUint32(uint256 value) internal pure returns (uint32) {
        if (value > type(uint32).max) {
            revert SafeCastOverflow();
        }
        return uint32(value);
    }
}
