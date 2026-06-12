// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

/**
 * @title TreeBase
 * @author Tree Protocol
 * @notice Core ERC-20 logic with 0 decimals.
 * @dev Implements balances, allowances, totalSupply.
 *
 * SECURITY_CONSIDERATIONS
 * - 0-decimals arithmetic: no fractional tokens exist. All transfers move exact whole units.
 * - Allowances: vulnerable to standard ERC-20 race condition. Users should prefer permit()
 *   or use increaseAllowance / decreaseAllowance.
 */
abstract contract TreeBase {
    // Custom errors
    error InsufficientBalance(address account, uint256 balance, uint256 amount);
    error InsufficientAllowance(address spender, uint256 allowance, uint256 amount);
    error TransferToZeroAddress();
    error TransferFromZeroAddress();
    error ApproveToZeroAddress();
    error ApproveFromZeroAddress();
    error DecreasedAllowanceBelowZero(address spender, uint256 currentAllowance, uint256 subtractedValue);
    error InvalidVValue();
    error SignatureMalleabilityDetected();

    // Events
    event Transfer(address indexed from, address indexed to, uint256 value);
    event Approval(address indexed owner, address indexed spender, uint256 value);

    // State variables
    uint256 public totalSupply;
    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;

    /**
     * @notice Returns the name of the token.
     */
    function name() public pure returns (string memory) {
        return "Tree";
    }

    /**
     * @notice Returns the symbol of the token.
     */
    function symbol() public pure returns (string memory) {
        return "TRE";
    }

    /**
     * @notice Returns the number of decimals used to get its user representation.
     * @dev Always 0. Each unit is exactly 1 whole token.
     */
    function decimals() public pure returns (uint8) {
        return 0;
    }

    /**
     * @notice Internal function to execute a transfer.
     * @param from Address to transfer from.
     * @param to Address to transfer to.
     * @param amount Amount to transfer.
     */
    function _transfer(address from, address to, uint256 amount) internal virtual {
        if (from == address(0)) revert TransferFromZeroAddress();
        if (to == address(0)) revert TransferToZeroAddress();

        _beforeTokenTransfer(from, to, amount);

        uint256 fromBalance = balanceOf[from];
        if (fromBalance < amount) {
            revert InsufficientBalance(from, fromBalance, amount);
        }
        
        unchecked {
            // Safe due to the check above
            balanceOf[from] = fromBalance - amount;
            // Overflow not possible: sum of balances == totalSupply <= MAX_SUPPLY
            balanceOf[to] += amount;
        }

        emit Transfer(from, to, amount);

        _afterTokenTransfer(from, to, amount);
    }

    /**
     * @notice Internal function to approve spender to spend amount tokens on behalf of owner.
     * @param owner Address of the token owner.
     * @param spender Address allowed to spend the tokens.
     * @param amount Amount of tokens allowed to be spent.
     */
    function _approve(address owner, address spender, uint256 amount) internal virtual {
        if (owner == address(0)) revert ApproveFromZeroAddress();
        if (spender == address(0)) revert ApproveToZeroAddress();

        allowance[owner][spender] = amount;
        emit Approval(owner, spender, amount);
    }

    /**
     * @notice Hook that is called before any transfer of tokens.
     * @dev Must be overridden by inherited contracts if needed.
     */
    function _beforeTokenTransfer(address from, address to, uint256 amount) internal virtual {}

    /**
     * @notice Hook that is called after any transfer of tokens.
     * @dev Must be overridden by inherited contracts if needed.
     */
    function _afterTokenTransfer(address from, address to, uint256 amount) internal virtual {}
}
