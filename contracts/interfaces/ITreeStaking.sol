// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

interface ITreeStaking {
    function stake(uint256 amount) external;
    function unstake(uint256 amount) external;
    function claimRewards() external;
    function depositRewards(uint256 amount) external;
    function rescueTokens(address _token, address to, uint256 amount) external;
    function setApy(uint256 newApyBps) external;
    function setMinLockPeriod(uint256 newPeriod) external;
}
