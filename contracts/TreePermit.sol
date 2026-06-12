// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "./TreeBase.sol";
import "./libraries/EIP712.sol";

/**
 * @title TreePermit
 * @author Tree Protocol
 * @notice ERC-2612 gasless approvals.
 *
 * SECURITY_CONSIDERATIONS
 * - Strict ECDSA s-value malleability guard.
 * - Nonce increments to prevent replay attacks.
 * - Deadline check.
 */
abstract contract TreePermit is TreeBase, EIP712 {
    mapping(address => uint256) public nonces;

    bytes32 private constant _PERMIT_TYPEHASH =
        keccak256("Permit(address owner,address spender,uint256 value,uint256 nonce,uint256 deadline)");

    // Custom errors
    error PermitExpired();
    error PermitInvalidSigner();

    /**
     * @notice Allows a token owner to sign an approval.
     */
    function permit(
        address owner,
        address spender,
        uint256 value,
        uint256 deadline,
        uint8 v,
        bytes32 r,
        bytes32 s
    ) public virtual {
        if (block.timestamp > deadline) revert PermitExpired();

        // ECDSA malleability guard
        if (uint256(s) > 0x7FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF5D576E7357A4501DDFE92F46681B20A0) {
            revert SignatureMalleabilityDetected();
        }
        if (v != 27 && v != 28) {
            revert InvalidVValue();
        }

        bytes32 structHash = keccak256(abi.encode(_PERMIT_TYPEHASH, owner, spender, value, nonces[owner]++, deadline));
        bytes32 hash = _hashTypedDataV4(structHash);

        address recoveredSigner = ecrecover(hash, v, r, s);
        
        if (recoveredSigner == address(0) || recoveredSigner != owner) {
            revert PermitInvalidSigner();
        }

        _approve(owner, spender, value);
    }
}
