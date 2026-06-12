// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "./TreeAccess.sol";
import "./TreeBase.sol";

/**
 * @title TreeTax
 * @author Tree Protocol
 * @notice Transfer tax logic with 2-step rate change and 1-day delay.
 *
 * SECURITY_CONSIDERATIONS
 * - 2-step delay prevents front-running of tax rate changes.
 * - 0-decimals arithmetic means small transfers (e.g., <100) will round tax down to 0. This is expected.
 */
abstract contract TreeTax is TreeAccess, TreeBase {
    uint256 public constant MAX_TAX_BPS = 1000; // 10%
    uint256 public constant TAX_CHANGE_DELAY = 1 days;

    uint256 public taxBps;
    uint256 public pendingTaxBps;
    uint256 public taxRateApplicableAt;

    address public treasuryAddress;

    mapping(address => bool) public exemptFromTax;

    // Custom errors
    error InvalidTaxRate(uint256 requested, uint256 max);
    error TaxChangeNotReady(uint256 applicableAt, uint256 current);
    error InvalidTreasuryAddress();

    // Events
    event TaxRateScheduled(uint256 pendingBps, uint256 applicableAt);
    event TaxRateUpdated(uint256 oldBps, uint256 newBps);
    event TaxCollected(address indexed from, uint256 taxAmount);
    event TaxExemptionSet(address indexed account, bool isExempt);
    event TreasuryUpdated(address indexed oldTreasury, address indexed newTreasury);

    constructor(address _treasury) {
        if (_treasury == address(0)) revert InvalidTreasuryAddress();
        treasuryAddress = _treasury;

        exemptFromTax[_treasury] = true;
        exemptFromTax[address(0)] = true;
        exemptFromTax[address(this)] = true;
        // Staking contract must be exempted post-deployment or during setup
    }

    /**
     * @notice Schedule a new tax rate.
     * @dev Restricted to TAXER_ROLE.
     */
    function scheduleTaxRate(uint256 newBps) public onlyRole(TAXER_ROLE) {
        if (newBps > MAX_TAX_BPS) revert InvalidTaxRate(newBps, MAX_TAX_BPS);
        pendingTaxBps = newBps;
        taxRateApplicableAt = block.timestamp + TAX_CHANGE_DELAY;
        emit TaxRateScheduled(newBps, taxRateApplicableAt);
    }

    /**
     * @notice Apply the scheduled tax rate after the delay.
     * @dev Anyone can call.
     */
    function applyTaxRate() public {
        if (taxRateApplicableAt == 0 || block.timestamp < taxRateApplicableAt) {
            revert TaxChangeNotReady(taxRateApplicableAt, block.timestamp);
        }
        uint256 oldBps = taxBps;
        taxBps = pendingTaxBps;
        taxRateApplicableAt = 0; // reset
        emit TaxRateUpdated(oldBps, taxBps);
    }

    /**
     * @notice Update treasury address.
     * @dev Restricted to TAXER_ROLE.
     */
    function setTreasuryAddress(address newTreasury) public onlyRole(TAXER_ROLE) {
        if (newTreasury == address(0)) revert InvalidTreasuryAddress();
        address oldTreasury = treasuryAddress;
        treasuryAddress = newTreasury;
        emit TreasuryUpdated(oldTreasury, newTreasury);
    }

    /**
     * @notice Set tax exemption for an account.
     * @dev Restricted to TAXER_ROLE.
     */
    function setTaxExemption(address account, bool isExempt) public onlyRole(TAXER_ROLE) {
        exemptFromTax[account] = isExempt;
        emit TaxExemptionSet(account, isExempt);
    }

    /**
     * @notice Hook that is called before any transfer of tokens.
     * @dev Handles tax collection.
     */
    function _transfer(address from, address to, uint256 amount) internal virtual override {
        // We override _transfer instead of _beforeTokenTransfer for tax
        // because we need to split the amount into taxAmount and netAmount.
        // It's cleaner to handle it here.
        if (from == address(0)) revert TransferFromZeroAddress();
        if (to == address(0)) revert TransferToZeroAddress();

        _beforeTokenTransfer(from, to, amount);

        uint256 taxAmount = 0;
        if (taxBps > 0 && !exemptFromTax[from] && !exemptFromTax[to] && from != to) {
            taxAmount = (amount * taxBps) / 10000;
        }

        uint256 netAmount = amount - taxAmount;

        uint256 fromBalance = balanceOf[from];
        if (fromBalance < amount) {
            revert InsufficientBalance(from, fromBalance, amount);
        }

        unchecked {
            balanceOf[from] = fromBalance - amount;
            
            if (taxAmount > 0) {
                balanceOf[treasuryAddress] += taxAmount;
                emit Transfer(from, treasuryAddress, taxAmount);
                emit TaxCollected(from, taxAmount);
            }
            
            balanceOf[to] += netAmount;
        }

        emit Transfer(from, to, netAmount);

        _afterTokenTransfer(from, to, amount);
    }
}
