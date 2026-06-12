// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

/**
 * @title EIP712
 * @author Tree Protocol
 * @notice Helper library for EIP-712 structured data hashing.
 *
 * SECURITY_CONSIDERATIONS
 * - ecrecover returning address(0) must be handled by the caller.
 * - ECDSA signature malleability guard is implemented in the caller (TreePermit, TreeVotes).
 */
abstract contract EIP712 {
    bytes32 private immutable _CACHED_DOMAIN_SEPARATOR;
    uint256 private immutable _CACHED_CHAIN_ID;
    address private immutable _CACHED_THIS;

    bytes32 private constant _TYPE_HASH =
        keccak256("EIP712Domain(string name,string version,uint256 chainId,address verifyingContract)");

    constructor(string memory name, string memory version) {
        _CACHED_CHAIN_ID = block.chainid;
        _CACHED_THIS = address(this);
        _CACHED_DOMAIN_SEPARATOR = _buildDomainSeparator(_TYPE_HASH, keccak256(bytes(name)), keccak256(bytes(version)));
    }

    /**
     * @notice Returns the domain separator for the current chain.
     */
    function _domainSeparatorV4() internal view returns (bytes32) {
        if (address(this) == _CACHED_THIS && block.chainid == _CACHED_CHAIN_ID) {
            return _CACHED_DOMAIN_SEPARATOR;
        } else {
            // Needed if the contract is upgraded (not applicable here, but good practice)
            // or if a fork happens.
            return _buildDomainSeparator(_TYPE_HASH, keccak256(bytes("Tree")), keccak256(bytes("1")));
        }
    }

    function _buildDomainSeparator(
        bytes32 typeHash,
        bytes32 nameHash,
        bytes32 versionHash
    ) private view returns (bytes32) {
        return keccak256(abi.encode(typeHash, nameHash, versionHash, block.chainid, address(this)));
    }

    /**
     * @notice Given an already https://eips.ethereum.org/EIPS/eip-712[EIP712] hashed struct, this
     * function returns the hash of the fully encoded EIP712 message for this domain.
     *
     * This hash can be used together with {ECDSA-recover} to obtain the signer of a message.
     */
    function _hashTypedDataV4(bytes32 structHash) internal view virtual returns (bytes32) {
        return keccak256(abi.encodePacked("\x19\x01", _domainSeparatorV4(), structHash));
    }
}
