// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "./TreeAccess.sol";
import "./TreeBase.sol";

/**
 * @title TreeMintable
 * @author Tree Protocol
 * @notice Allows MINTER_ROLE to mint tokens up to MAX_SUPPLY.
 *
 * SECURITY_CONSIDERATIONS
 * - Minting can be permanently disabled via disableMinting(). This is a one-way door.
 * - MAX_SUPPLY is an immutable hard cap.
 */
abstract contract TreeMintable is TreeAccess, TreeBase {
    uint256 public immutable MAX_SUPPLY;
    bool public mintingPermanentlyDisabled;

    // Custom errors
    error ExceedsMaxSupply(uint256 requested, uint256 max);
    error MintToZeroAddress();
    error MintingDisabled();

    // Events
    event Minted(address indexed to, uint256 amount, address indexed minter);
    event MintingDisabledEvent(address indexed caller);

    constructor(uint256 maxSupply) {
        MAX_SUPPLY = maxSupply;
    }

    /**
     * @notice Mints `amount` new tokens for `to`.
     * @dev Restricted to MINTER_ROLE.
     */
    function mint(address to, uint256 amount) public onlyRole(MINTER_ROLE) {
        if (mintingPermanentlyDisabled) revert MintingDisabled();
        if (to == address(0)) revert MintToZeroAddress();
        if (totalSupply + amount > MAX_SUPPLY) revert ExceedsMaxSupply(totalSupply + amount, MAX_SUPPLY);

        _beforeTokenTransfer(address(0), to, amount);

        unchecked {
            totalSupply += amount;
            balanceOf[to] += amount;
        }

        emit Transfer(address(0), to, amount);
        emit Minted(to, amount, msg.sender);

        _afterTokenTransfer(address(0), to, amount);
    }

    /**
     * @notice Permanently disables minting.
     * @dev Restricted to ADMIN_ROLE. This is a one-way door. Cannot be undone.
     */
    function disableMinting() public onlyRole(ADMIN_ROLE) {
        if (mintingPermanentlyDisabled) revert MintingDisabled();
        mintingPermanentlyDisabled = true;
        emit MintingDisabledEvent(msg.sender);
    }
}
