// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

/**
 * @title TreeAccess
 * @author Tree Protocol
 * @notice Custom RBAC for Tree ecosystem.
 * @dev Roles: ADMIN, MINTER, PAUSER, TAXER, STAKER_MANAGER. Two-step admin transfer.
 *
 * SECURITY_CONSIDERATIONS
 * - ADMIN_ROLE must be transferred to a multisig post-deployment.
 * - 2-step admin transfer protects against accidental assignment to invalid addresses.
 * - Roles cannot elevate themselves.
 */
abstract contract TreeAccess {
    bytes32 public constant ADMIN_ROLE = keccak256("ADMIN_ROLE");
    bytes32 public constant MINTER_ROLE = keccak256("MINTER_ROLE");
    bytes32 public constant PAUSER_ROLE = keccak256("PAUSER_ROLE");
    bytes32 public constant TAXER_ROLE = keccak256("TAXER_ROLE");
    bytes32 public constant STAKER_MANAGER_ROLE = keccak256("STAKER_MANAGER_ROLE");

    mapping(bytes32 => mapping(address => bool)) private _roles;
    
    address public pendingAdmin;
    address public proposingAdmin;

    // Custom errors
    error AccessControlUnauthorizedAccount(address account, bytes32 neededRole);
    error InvalidRoleAdminTransfer();
    error NotPendingAdmin();

    // Events
    event RoleGranted(bytes32 indexed role, address indexed account, address indexed sender);
    event RoleRevoked(bytes32 indexed role, address indexed account, address indexed sender);
    event AdminTransferProposed(address indexed currentAdmin, address indexed pendingAdmin);
    event AdminTransferCompleted(address indexed oldAdmin, address indexed newAdmin);

    modifier onlyRole(bytes32 role) {
        _checkRole(role, msg.sender);
        _;
    }

    constructor() {
        // Deployer gets admin role initially. It will be revoked by script 08.
        _grantRole(ADMIN_ROLE, msg.sender);
    }

    /**
     * @notice Returns `true` if `account` has been granted `role`.
     */
    function hasRole(bytes32 role, address account) public view returns (bool) {
        return _roles[role][account];
    }

    /**
     * @dev Reverts with an standard error if `msg.sender` is missing `role`.
     */
    function _checkRole(bytes32 role, address account) internal view virtual {
        if (!hasRole(role, account)) {
            revert AccessControlUnauthorizedAccount(account, role);
        }
    }

    /**
     * @notice Grants `role` to `account`.
     * @dev Restricted to ADMIN_ROLE.
     */
    function grantRole(bytes32 role, address account) public virtual onlyRole(ADMIN_ROLE) {
        _grantRole(role, account);
    }

    /**
     * @notice Revokes `role` from `account`.
     * @dev Restricted to ADMIN_ROLE.
     */
    function revokeRole(bytes32 role, address account) public virtual onlyRole(ADMIN_ROLE) {
        _revokeRole(role, account);
    }

    /**
     * @notice Revokes `role` from the calling account.
     */
    function renounceRole(bytes32 role) public virtual {
        _revokeRole(role, msg.sender);
    }

    /**
     * @notice Propose a new admin. Step 1 of the two-step admin transfer.
     * @dev Restricted to ADMIN_ROLE.
     */
    function proposeAdminTransfer(address newAdmin) public virtual onlyRole(ADMIN_ROLE) {
        pendingAdmin = newAdmin;
        proposingAdmin = msg.sender;
        emit AdminTransferProposed(msg.sender, newAdmin);
    }

    /**
     * @notice Accepts the admin transfer. Step 2.
     * @dev Must be called by pendingAdmin. Revokes admin from the previous one.
     */
    function acceptAdminTransfer() public virtual {
        if (msg.sender != pendingAdmin) revert NotPendingAdmin();
        address oldAdmin = proposingAdmin;
        
        _revokeRole(ADMIN_ROLE, oldAdmin);
        _grantRole(ADMIN_ROLE, pendingAdmin);
        
        emit AdminTransferCompleted(oldAdmin, pendingAdmin);
        
        pendingAdmin = address(0);
        proposingAdmin = address(0);
    }

    function _grantRole(bytes32 role, address account) internal virtual {
        if (!hasRole(role, account)) {
            _roles[role][account] = true;
            emit RoleGranted(role, account, msg.sender);
        }
    }

    function _revokeRole(bytes32 role, address account) internal virtual {
        if (hasRole(role, account)) {
            _roles[role][account] = false;
            emit RoleRevoked(role, account, msg.sender);
        }
    }
}
