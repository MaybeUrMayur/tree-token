// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "./TreeAccess.sol";
import "./TreeBase.sol";
import "./TreePausable.sol";
import "./TreeBurnable.sol";
import "./TreeMintable.sol";
import "./TreeTax.sol";
import "./TreePermit.sol";
import "./TreeVotes.sol";

/**
 * @title Tree Token
 * @author Tree Protocol
 * @notice Production-Grade ERC-20 on Polygon.
 * @dev Composes all modules. 
 *
 * SECURITY_CONSIDERATIONS
 * - 0-decimals arithmetic strictly enforced.
 * - See individual inherited modules for specific mitigations.
 */
contract Tree is
    TreeAccess,
    TreePausable,
    TreeBurnable,
    TreeMintable,
    TreeTax,
    TreePermit,
    TreeVotes
{
    constructor(address initialTreasury)
        TreeAccess()
        TreeMintable(1_000_000)
        TreeTax(initialTreasury)
        EIP712("Tree", "1")
    {
        // Initial setup handled in constructors of inherited contracts.
    }

    /**
     * @notice ERC-20 transfer.
     */
    function transfer(address to, uint256 amount) public returns (bool) {
        _transfer(msg.sender, to, amount);
        return true;
    }

    /**
     * @notice ERC-20 approve.
     * @dev Note the race condition. Prefer permit() or increase/decrease allowance.
     */
    function approve(address spender, uint256 amount) public returns (bool) {
        _approve(msg.sender, spender, amount);
        return true;
    }

    /**
     * @notice Increases allowance. Mitigation for ERC-20 approve race condition.
     */
    function increaseAllowance(address spender, uint256 addedValue) public returns (bool) {
        _approve(msg.sender, spender, allowance[msg.sender][spender] + addedValue);
        return true;
    }

    /**
     * @notice Decreases allowance. Mitigation for ERC-20 approve race condition.
     */
    function decreaseAllowance(address spender, uint256 subtractedValue) public returns (bool) {
        uint256 currentAllowance = allowance[msg.sender][spender];
        if (currentAllowance < subtractedValue) revert DecreasedAllowanceBelowZero(spender, currentAllowance, subtractedValue);
        unchecked {
            _approve(msg.sender, spender, currentAllowance - subtractedValue);
        }
        return true;
    }

    /**
     * @notice ERC-20 transferFrom.
     */
    function transferFrom(address from, address to, uint256 amount) public returns (bool) {
        uint256 currentAllowance = allowance[from][msg.sender];
        if (currentAllowance < amount) revert InsufficientAllowance(msg.sender, currentAllowance, amount);
        
        _transfer(from, to, amount);
        
        unchecked {
            _approve(from, msg.sender, currentAllowance - amount);
        }
        
        return true;
    }

    /**
     * @dev Resolves C3 linearization for _beforeTokenTransfer.
     */
    function _beforeTokenTransfer(address from, address to, uint256 amount) internal override(TreeBase, TreePausable) {
        TreePausable._beforeTokenTransfer(from, to, amount);
    }

    /**
     * @dev Resolves C3 linearization for _afterTokenTransfer.
     */
    function _afterTokenTransfer(address from, address to, uint256 amount) internal override(TreeBase, TreeVotes) {
        TreeVotes._afterTokenTransfer(from, to, amount);
    }

    /**
     * @dev Resolves C3 linearization for _transfer.
     */
    function _transfer(address from, address to, uint256 amount) internal override(TreeBase, TreeTax) {
        TreeTax._transfer(from, to, amount);
    }
}
