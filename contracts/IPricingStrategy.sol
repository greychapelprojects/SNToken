// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

interface IPricingStrategy {
    function price(uint256 nextNumber) external view returns (uint256);
}
