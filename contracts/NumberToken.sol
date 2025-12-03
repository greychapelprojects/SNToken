// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "@openzeppelin/contracts/utils/Strings.sol";
import "@openzeppelin/contracts/utils/Base64.sol";


import "./IPricingStrategy.sol";

contract NumberToken is ERC721, Ownable, ReentrancyGuard {
    using Strings for uint256;

    uint256 public nextNumber = 1;
    IPricingStrategy public pricingStrategy;

    uint256 public constant MAX_SUPPLY = 5001;

    bool public mintingFrozen;
    uint256 public lastPricingStrategyChange;
    uint256 public constant MIN_STRATEGY_CHANGE_DELAY = 1 days;

    event NumberMinted(address indexed minter, uint256 indexed tokenId, uint256 pricePaid);
    event PricingStrategyChanged(
        address indexed oldStrategy,
        address indexed newStrategy,
        uint256 effectiveFromNumber
    );
    event MintingFrozen(bool frozen);
    event Withdraw(address indexed to, uint256 amount);

    constructor(
        string memory name_,
        string memory symbol_,
        address initialPricingStrategy,
        address initialOwner
    )
        ERC721(name_, symbol_)
        Ownable(initialOwner)
    {
        require(initialPricingStrategy != address(0), "Invalid pricing strategy");

        pricingStrategy = IPricingStrategy(initialPricingStrategy);
        lastPricingStrategyChange = block.timestamp;
    }


    function currentPrice() public view returns (uint256) {
        require(address(pricingStrategy) != address(0), "No pricing strategy");
        return pricingStrategy.price(nextNumber);
    }

    function rarityTier(uint256 tokenId) public pure returns (uint8) {
        if (tokenId == 1 || tokenId == 5001) {
            return 1;
        }

        if (
            (tokenId >= 2 && tokenId <= 10) ||
            tokenId == 42 ||
            tokenId == 67 ||
            tokenId == 69 ||
            tokenId == 77 ||
            tokenId == 100 ||
            tokenId == 420 ||
            tokenId == 666 ||
            tokenId == 1000 ||
            tokenId == 5000 ||
            tokenId == 1111 ||
            tokenId == 2222 ||
            tokenId == 3333 ||
            tokenId == 4444 ||
            tokenId == 1502
        ) {
            return 2;
        }

        if (
            (tokenId >= 11 && tokenId <= 99) ||
            tokenId == 111 ||
            tokenId == 222 ||
            tokenId == 333 ||
            tokenId == 444 ||
            tokenId == 555 ||
            tokenId == 777 ||
            tokenId == 888 ||
            tokenId == 999 ||
            tokenId == 2000 ||
            tokenId == 3000 ||
            tokenId == 4000
        ) {
            return 3;
        }

        if (tokenId >= 101 && tokenId <= 998) {
            return 4;
        }

        if (tokenId >= 1001 && tokenId <= 4999) {
            return 5;
        }
        return 5;
    }


    function mintNext() external payable nonReentrant {
        require(!mintingFrozen, "Minting is frozen");
        require(address(pricingStrategy) != address(0), "No pricing strategy");
        require(nextNumber <= MAX_SUPPLY, "All numbers have been minted");

        uint256 price = pricingStrategy.price(nextNumber);
        require(msg.value == price, "Incorrect ETH amount");

        uint256 tokenId = nextNumber;
        nextNumber++;

        _safeMint(msg.sender, tokenId);

        emit NumberMinted(msg.sender, tokenId, price);
    }


    function setPricingStrategy(address newStrategy) external onlyOwner {
        require(newStrategy != address(0), "Invalid pricing strategy");
        require(
            block.timestamp >= lastPricingStrategyChange + MIN_STRATEGY_CHANGE_DELAY,
            "Pricing strategy change too soon"
        );

        address old = address(pricingStrategy);
        pricingStrategy = IPricingStrategy(newStrategy);
        lastPricingStrategyChange = block.timestamp;

        emit PricingStrategyChanged(old, newStrategy, nextNumber);
    }

    function setMintingFrozen(bool frozen) external onlyOwner {
        mintingFrozen = frozen;
        emit MintingFrozen(frozen);
    }

    function withdraw(address payable to) external onlyOwner nonReentrant {
        require(to != address(0), "Invalid recipient");
        uint256 balance = address(this).balance;
        require(balance > 0, "Nothing to withdraw");

        (bool success, ) = to.call{value: balance}("");
        require(success, "Withdraw failed");

        emit Withdraw(to, balance);
    }


    function tokenURI(uint256 tokenId) public view override returns (string memory) {
        require(ownerOf(tokenId) != address(0), "ERC721: invalid token ID");

        string memory numberStr = tokenId.toString();
        string memory name = string.concat("SNToken ", numberStr);
        string memory description =
            "Sequential Number Token (SNToken). Each token is a unique integer in an on-chain sequence.";

        uint8 tier = rarityTier(tokenId);
        string memory tierLabel;
        if (tier == 1) {
            tierLabel = "Tier 1 - Mythic";
        } else if (tier == 2) {
            tierLabel = "Tier 2 - Legendary";
        } else if (tier == 3) {
            tierLabel = "Tier 3 - Rare";
        } else if (tier == 4) {
            tierLabel = "Tier 4 - Uncommon";
        } else {
            tierLabel = "Tier 5 - Common";
        }

        string memory special = "";
        if (tokenId == 1502) {
        }

        string memory svg = _generateSvg(numberStr, tokenId, tier, special);
        string memory image = string.concat(
            "data:image/svg+xml;base64,",
            Base64.encode(bytes(svg))
        );

        bytes memory attributes = abi.encodePacked(
            "[",
                "{",
                    "\"trait_type\":\"Number\",\"value\":\"", numberStr, "\"",
                "},",
                "{",
                    "\"trait_type\":\"Rarity Tier\",\"value\":\"", tierLabel, "\"",
                "}"
        );

        if (bytes(special).length > 0) {
            attributes = abi.encodePacked(
                attributes,
                ",",
                "{",
                    "\"trait_type\":\"Special\",\"value\":\"", special, "\"",
                "}"
            );
        }

        attributes = abi.encodePacked(attributes, "]");

        bytes memory json = abi.encodePacked(
            "{",
                "\"name\":\"", name, "\",",
                "\"description\":\"", description, "\",",
                "\"image\":\"", image, "\",",
                "\"attributes\":", attributes,
            "}"
        );

        return string.concat(
            "data:application/json;base64,",
            Base64.encode(json)
        );
    }

    function _fontSize(uint256 tokenId) internal pure returns (string memory) {
        uint256 len = bytes(Strings.toString(tokenId)).length;

        if (len == 1) return "148";
        if (len == 2) return "122";
        if (len == 3) return "98";
        return "78";
    }


    function _generateSvg(
        string memory numberStr,
        uint256 tokenId,
        uint8 tier,
        string memory special
    ) internal pure returns (string memory) {
        string memory c1;
        string memory c2;
        string memory c3;
        string memory frameColor;
        string memory badgeMain;
        string memory badgeSub;

        if (tier == 1) {
            c1 = "#facc15";
            c2 = "#f97316";
            c3 = "#fb923c";
            frameColor = "rgba(23,23,23,0.9)";
            badgeMain = "MYTHIC";
        } else if (tier == 2) {
            c1 = "#3b82f6";
            c2 = "#a855f7";
            c3 = "#f97316";
            frameColor = "rgba(15,23,42,0.92)";
            badgeMain = "LEGENDARY";
        } else if (tier == 3) {
            c1 = "#22c55e";
            c2 = "#14b8a6";
            c3 = "#0ea5e9";
            frameColor = "rgba(15,23,42,0.9)";
            badgeMain = "RARE";
        } else if (tier == 4) {
            c1 = "#6366f1";
            c2 = "#8b5cf6";
            c3 = "#ec4899";
            frameColor = "rgba(15,23,42,0.9)";
            badgeMain = "UNCOMMON";
        } else {
            c1 = "#0ea5e9";
            c2 = "#6366f1";
            c3 = "#334155";
            frameColor = "rgba(15,23,42,0.9)";
            badgeMain = "COMMON";
        }

        if (bytes(special).length > 0) {
            badgeSub = special;
        }

        return string(
            abi.encodePacked(
                "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 400 400' shape-rendering='geometricPrecision'>",
                    "<defs>",
                        "<linearGradient id='g' x1='0%' y1='0%' x2='100%' y2='100%'>",
                            "<stop offset='0%' stop-color='", c1, "'/>",
                            "<stop offset='50%' stop-color='", c2, "'/>",
                            "<stop offset='100%' stop-color='", c3, "'/>",
                        "</linearGradient>",
                    "</defs>",
                    "<rect x='32' y='32' width='336' height='336' rx='48' fill='url(#g)' />",
                    
                    "<text x='74' y='89' ",
                        "font-family='system-ui, -apple-system, BlinkMacSystemFont, Segoe UI, sans-serif' ",
                        "font-size='11' font-weight='700' fill='#e5e7eb' letter-spacing='0.18em'>",
                        badgeMain,
                    "</text>",

                    "<text x='50%' y='55%' text-anchor='middle' font-family='system-ui' "
                    "font-size='", _fontSize(tokenId), "' font-weight='800' fill='#f9fafb'>",
                    numberStr,
                    "</text>"


                    "<text x='50%' y='72%' text-anchor='middle' ",
                        "font-family='system-ui, -apple-system, BlinkMacSystemFont, Segoe UI, sans-serif' ",
                        "font-size='22' font-weight='600' letter-spacing='8' fill='rgba(249,250,251,0.9)'>",
                        "SNToken",
                    "</text>",

                "</svg>"
            )
        );
    }
}
