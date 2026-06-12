// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "./SafeCast.sol";

/**
 * @title Checkpoints
 * @author Tree Protocol
 * @notice Binary-search checkpoint library for ERC-20Votes.
 */
library Checkpoints {
    using SafeCast for uint256;

    struct Checkpoint {
        uint32 fromBlock;
        uint224 votes;
    }

    struct History {
        Checkpoint[] _checkpoints;
    }

    /**
     * @notice Pushes a new checkpoint to the history.
     */
    function push(History storage self, uint256 op, uint256 delta) internal returns (uint256 oldVotes, uint256 newVotes) {
        uint256 pos = self._checkpoints.length;
        oldVotes = pos == 0 ? 0 : self._checkpoints[pos - 1].votes;

        if (op == 0) { // Add
            newVotes = oldVotes + delta;
        } else { // Subtract
            newVotes = oldVotes - delta;
        }

        uint32 blockNumber = block.number.toUint32();

        if (pos > 0 && self._checkpoints[pos - 1].fromBlock == blockNumber) {
            self._checkpoints[pos - 1].votes = newVotes.toUint224();
        } else {
            self._checkpoints.push(Checkpoint({fromBlock: blockNumber, votes: newVotes.toUint224()}));
        }
    }

    /**
     * @notice Returns the value at a given block number using binary search.
     */
    function getAtBlock(History storage self, uint256 blockNumber) internal view returns (uint256) {
        uint256 len = self._checkpoints.length;
        if (len == 0) return 0;
        if (blockNumber >= self._checkpoints[len - 1].fromBlock) {
            return self._checkpoints[len - 1].votes;
        }
        if (blockNumber < self._checkpoints[0].fromBlock) {
            return 0;
        }

        uint256 low = 0;
        uint256 high = len - 1;

        while (low < high) {
            uint256 mid = high - (high - low) / 2; // ceil(low + high) / 2
            if (self._checkpoints[mid].fromBlock > blockNumber) {
                high = mid - 1;
            } else {
                low = mid;
            }
        }
        return self._checkpoints[low].votes;
    }

    function latest(History storage self) internal view returns (uint256) {
        uint256 len = self._checkpoints.length;
        return len == 0 ? 0 : self._checkpoints[len - 1].votes;
    }
}
