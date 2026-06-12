// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

interface ITreeVesting {
    function createSchedule(
        address beneficiary,
        uint256 start,
        uint256 cliff,
        uint256 duration,
        uint256 amount,
        bool revocable
    ) external;

    function release(address beneficiary) external;
    function revoke(address beneficiary) external;
}
