// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import "./IPricingStrategy.sol";
import "@openzeppelin/contracts/access/Ownable.sol";

contract LinearPricing is IPricingStrategy, Ownable {
    uint256 public basePrice;
    uint256 public step;

    event PricingParamsUpdated(uint256 basePrice, uint256 step);

    constructor(uint256 _basePrice, uint256 _step, address initialOwner)
        Ownable(initialOwner)
    {
        basePrice = _basePrice;
        step = _step;

        emit PricingParamsUpdated(_basePrice, _step);
    }

    function setPricingParams(uint256 _basePrice, uint256 _step) external onlyOwner {
        basePrice = _basePrice;
        step = _step;
        emit PricingParamsUpdated(_basePrice, _step);
    }

    function price(uint256 nextNumber) external view override returns (uint256) {
        require(nextNumber >= 1, "Invalid number");
        return basePrice + step * (nextNumber - 1);
    }
}
