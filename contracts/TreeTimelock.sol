// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

/**
 * @title TreeTimelock
 * @author Tree Protocol
 * @notice Enforces a minimum delay for governance execution.
 *
 * SECURITY_CONSIDERATIONS
 * - MIN_DELAY is immutable and strictly enforced.
 */
contract TreeTimelock {
    uint256 public immutable MIN_DELAY = 2 days;

    mapping(bytes32 => uint256) public timestamps;

    address public proposer;
    address public executor;
    address public guardian;

    // Custom errors
    error DelayTooShort(uint256 delay, uint256 minDelay);
    error Unauthorized();
    error OperationAlreadyScheduled();
    error OperationNotReady();
    error OperationAlreadyExecuted();
    error UnderlyingTransactionReverted();

    // Events
    event CallScheduled(bytes32 indexed id, uint256 indexed index, address target, uint256 value, bytes data, bytes32 predecessor, uint256 delay);
    event CallExecuted(bytes32 indexed id, uint256 indexed index, address target, uint256 value, bytes data);
    event Cancelled(bytes32 indexed id);

    modifier onlyRole(address roleAddress) {
        if (msg.sender != roleAddress && roleAddress != address(0)) revert Unauthorized();
        _;
    }

    constructor(address _proposer, address _executor, address _guardian) {
        proposer = _proposer;
        executor = _executor;
        guardian = _guardian;
    }

    function hashOperation(address target, uint256 value, bytes calldata data, bytes32 predecessor, bytes32 salt) public pure returns (bytes32) {
        return keccak256(abi.encode(target, value, data, predecessor, salt));
    }

    function schedule(
        address target,
        uint256 value,
        bytes calldata data,
        bytes32 predecessor,
        bytes32 salt,
        uint256 delay
    ) public onlyRole(proposer) {
        if (delay < MIN_DELAY) revert DelayTooShort(delay, MIN_DELAY);

        bytes32 id = hashOperation(target, value, data, predecessor, salt);
        if (timestamps[id] != 0) revert OperationAlreadyScheduled();

        timestamps[id] = block.timestamp + delay;
        emit CallScheduled(id, 0, target, value, data, predecessor, delay);
    }

    function execute(
        address target,
        uint256 value,
        bytes calldata data,
        bytes32 predecessor,
        bytes32 salt
    ) public payable onlyRole(executor) {
        bytes32 id = hashOperation(target, value, data, predecessor, salt);
        uint256 timestamp = timestamps[id];

        if (timestamp == 0) revert OperationNotReady();
        if (block.timestamp < timestamp) revert OperationNotReady();

        timestamps[id] = 1; // Mark as executed

        (bool success, ) = target.call{value: value}(data);
        if (!success) revert UnderlyingTransactionReverted();

        emit CallExecuted(id, 0, target, value, data);
    }

    function cancel(bytes32 id) public onlyRole(guardian) {
        if (timestamps[id] == 0 || timestamps[id] == 1) revert OperationNotReady();
        timestamps[id] = 0;
        emit Cancelled(id);
    }

    // Required for receiving ETH if needed
    receive() external payable {}
}
