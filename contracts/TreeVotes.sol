// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "./TreeBase.sol";
import "./libraries/Checkpoints.sol";
import "./libraries/EIP712.sol";
import "./libraries/SafeCast.sol";

/**
 * @title TreeVotes
 * @author Tree Protocol
 * @notice ERC-20Votes for governance snapshots.
 *
 * SECURITY_CONSIDERATIONS
 * - Voting power is not automatically delegated (to save gas). Users must self-delegate.
 * - Historical lookups must be strict < block.number to prevent flash loan attacks.
 */
abstract contract TreeVotes is TreeBase, EIP712 {
    using Checkpoints for Checkpoints.History;
    using SafeCast for uint256;

    bytes32 private constant _DELEGATION_TYPEHASH =
        keccak256("Delegation(address delegatee,uint256 nonce,uint256 expiry)");

    mapping(address => address) private _delegates;
    mapping(address => Checkpoints.History) private _checkpoints;
    Checkpoints.History private _totalSupplyCheckpoints;

    mapping(address => uint256) public delegationNonces;

    // Custom errors
    error FutureBlockNumber(uint256 blockNumber, uint256 currentBlock);
    error DelegationExpired();
    error DelegationInvalidSigner();

    // Events
    event DelegateChanged(address indexed delegator, address indexed fromDelegate, address indexed toDelegate);
    event DelegateVotesChanged(address indexed delegate, uint256 previousBalance, uint256 newBalance);

    /**
     * @notice Get the delegate that `account` has chosen.
     */
    function delegates(address account) public view returns (address) {
        return _delegates[account];
    }

    /**
     * @notice Get current voting power for `account`.
     */
    function getVotes(address account) public view returns (uint256) {
        return _checkpoints[account].latest();
    }

    /**
     * @notice Get voting power for `account` at a specific block.
     * @dev Reverts if blockNumber >= block.number
     */
    function getPastVotes(address account, uint256 blockNumber) public view returns (uint256) {
        if (blockNumber >= block.number) revert FutureBlockNumber(blockNumber, block.number);
        return _checkpoints[account].getAtBlock(blockNumber);
    }

    /**
     * @notice Get total supply at a specific block.
     */
    function getPastTotalSupply(uint256 blockNumber) public view returns (uint256) {
        if (blockNumber >= block.number) revert FutureBlockNumber(blockNumber, block.number);
        return _totalSupplyCheckpoints.getAtBlock(blockNumber);
    }

    /**
     * @notice Delegate voting power to `delegatee`.
     */
    function delegate(address delegatee) public virtual {
        _delegate(msg.sender, delegatee);
    }

    /**
     * @notice Delegate voting power by signature.
     */
    function delegateBySig(
        address delegatee,
        uint256 nonce,
        uint256 expiry,
        uint8 v,
        bytes32 r,
        bytes32 s
    ) public virtual {
        if (block.timestamp > expiry) revert DelegationExpired();
        
        if (uint256(s) > 0x7FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF5D576E7357A4501DDFE92F46681B20A0) {
            revert SignatureMalleabilityDetected();
        }
        if (v != 27 && v != 28) {
            revert InvalidVValue();
        }

        bytes32 structHash = keccak256(abi.encode(_DELEGATION_TYPEHASH, delegatee, nonce, expiry));
        bytes32 hash = _hashTypedDataV4(structHash);

        address signer = ecrecover(hash, v, r, s);
        if (signer == address(0) || nonce != delegationNonces[signer]++) {
            revert DelegationInvalidSigner();
        }

        _delegate(signer, delegatee);
    }

    function _delegate(address delegator, address delegatee) internal virtual {
        address currentDelegate = delegates(delegator);
        uint256 delegatorBalance = balanceOf[delegator];
        _delegates[delegator] = delegatee;

        emit DelegateChanged(delegator, currentDelegate, delegatee);

        _moveVotingPower(currentDelegate, delegatee, delegatorBalance);
    }

    function _moveVotingPower(address src, address dst, uint256 amount) private {
        if (src != dst && amount > 0) {
            if (src != address(0)) {
                (uint256 oldVotes, uint256 newVotes) = _checkpoints[src].push(1, amount); // 1 = Subtract
                emit DelegateVotesChanged(src, oldVotes, newVotes);
            }
            if (dst != address(0)) {
                (uint256 oldVotes, uint256 newVotes) = _checkpoints[dst].push(0, amount); // 0 = Add
                emit DelegateVotesChanged(dst, oldVotes, newVotes);
            }
        }
    }

    /**
     * @notice Overrides _afterTokenTransfer to move voting power.
     */
    function _afterTokenTransfer(address from, address to, uint256 amount) internal virtual override {
        super._afterTokenTransfer(from, to, amount);

        _moveVotingPower(delegates(from), delegates(to), amount);

        if (from == address(0)) { // Mint
            _totalSupplyCheckpoints.push(0, amount); // Add
        } else if (to == address(0)) { // Burn
            _totalSupplyCheckpoints.push(1, amount); // Subtract
        }
    }
}
