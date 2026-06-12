// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "./TreeBase.sol";

/**
 * @title TreeBurnable
 * @author Tree Protocol
 * @notice Allows token holders to destroy their tokens.
 *
 * SECURITY_CONSIDERATIONS
 * - Decrease allowance AFTER burn to prevent race condition.
 */
abstract contract TreeBurnable is TreeBase {
    /**
     * @notice Destroys `amount` tokens from the caller.
     */
    function burn(uint256 amount) public virtual {
        _burn(msg.sender, amount);
    }

    /**
     * @notice Destroys `amount` tokens from `account`, deducting from the caller's allowance.
     */
    function burnFrom(address account, uint256 amount) public virtual {
        uint256 currentAllowance = allowance[account][msg.sender];
        if (currentAllowance < amount) {
            revert InsufficientAllowance(msg.sender, currentAllowance, amount);
        }
        
        _burn(account, amount);
        
        // Decrease allowance AFTER burn
        unchecked {
            _approve(account, msg.sender, currentAllowance - amount);
        }
    }

    function _burn(address account, uint256 amount) internal virtual {
        // We reuse _transfer to address(0) to trigger _beforeTokenTransfer hooks.
        // But the balances logic in _transfer works properly, EXCEPT totalSupply isn't decreased.
        // Let's implement _burn specifically to decrease totalSupply.
        
        if (account == address(0)) revert TransferFromZeroAddress();

        _beforeTokenTransfer(account, address(0), amount);

        uint256 accountBalance = balanceOf[account];
        if (accountBalance < amount) {
            revert InsufficientBalance(account, accountBalance, amount);
        }

        unchecked {
            balanceOf[account] = accountBalance - amount;
            totalSupply -= amount;
        }

        emit Transfer(account, address(0), amount);

        _afterTokenTransfer(account, address(0), amount);
    }
}
