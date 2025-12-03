// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "@openzeppelin/contracts/token/ERC721/IERC721.sol";
import "@openzeppelin/contracts/access/Ownable.sol";

contract NumberTokenMarketplace is ReentrancyGuard, Ownable {
    IERC721 public immutable numberToken;

    struct Listing {
        address seller;
        uint256 price;
    }

    mapping(uint256 => Listing) public listings;

    uint256 public feeBps;
    address public feeRecipient;

    bool public marketplacePaused;

    event MarketplacePaused(bool paused);

    event Listed(uint256 indexed tokenId, address indexed seller, uint256 price);
    event Unlisted(uint256 indexed tokenId, address indexed seller);
    event Purchased(
        uint256 indexed tokenId,
        address indexed seller,
        address indexed buyer,
        uint256 price,
        uint256 feeAmount
    );
    event PriceUpdated(uint256 indexed tokenId, uint256 oldPrice, uint256 newPrice);
    event FeeUpdated(uint256 oldFeeBps, uint256 newFeeBps);
    event FeeRecipientUpdated(address oldRecipient, address newRecipient);

    modifier notPaused() {
        require(!marketplacePaused, "Marketplace paused");
        _;
    }

    constructor(address _numberToken, uint256 _feeBps, address _feeRecipient, address initialOwner)
        Ownable(initialOwner)
    {
        require(_numberToken != address(0), "Invalid token address");
        require(_feeRecipient != address(0), "Invalid fee recipient");
        require(_feeBps <= 2000, "Fee too high");

        numberToken = IERC721(_numberToken);
        feeBps = _feeBps;
        feeRecipient = _feeRecipient;
    }

    function setFeeBps(uint256 _feeBps) external onlyOwner {
        require(_feeBps <= 2000, "Fee too high");
        uint256 old = feeBps;
        feeBps = _feeBps;
        emit FeeUpdated(old, _feeBps);
    }

    function setFeeRecipient(address _feeRecipient) external onlyOwner {
        require(_feeRecipient != address(0), "Invalid fee recipient");
        address old = feeRecipient;
        feeRecipient = _feeRecipient;
        emit FeeRecipientUpdated(old, _feeRecipient);
    }

    function setMarketplacePaused(bool paused) external onlyOwner {
        marketplacePaused = paused;
        emit MarketplacePaused(paused);
    }

    function list(uint256 tokenId, uint256 price) external notPaused {
        require(price > 0, "Price must be > 0");

        address owner = numberToken.ownerOf(tokenId);
        require(msg.sender == owner, "Not token owner");

        require(
            numberToken.getApproved(tokenId) == address(this) ||
                numberToken.isApprovedForAll(owner, address(this)),
            "Marketplace not approved"
        );

        listings[tokenId] = Listing({seller: owner, price: price});
        emit Listed(tokenId, owner, price);
    }

    function updatePrice(uint256 tokenId, uint256 newPrice) external {
        require(newPrice > 0, "Price must be > 0");
        Listing storage listing = listings[tokenId];
        require(listing.seller != address(0), "Not listed");
        require(msg.sender == listing.seller, "Not seller");

        uint256 oldPrice = listing.price;
        listing.price = newPrice;

        emit PriceUpdated(tokenId, oldPrice, newPrice);
    }

    function cancel(uint256 tokenId) external {
        Listing memory listing = listings[tokenId];
        require(listing.seller != address(0), "Not listed");
        require(msg.sender == listing.seller, "Not seller");

        delete listings[tokenId];
        emit Unlisted(tokenId, listing.seller);
    }

    function buy(uint256 tokenId) external payable nonReentrant notPaused {
        Listing memory listing = listings[tokenId];
        require(listing.seller != address(0), "Not listed");
        require(msg.value == listing.price, "Incorrect price");

        delete listings[tokenId];

        uint256 feeAmount = (msg.value * feeBps) / 10000;
        uint256 sellerAmount = msg.value - feeAmount;

        numberToken.safeTransferFrom(listing.seller, msg.sender, tokenId);

        if (feeAmount > 0) {
            (bool feeOk, ) = payable(feeRecipient).call{value: feeAmount}("");
            require(feeOk, "Fee payout failed");
        }

        (bool ok, ) = payable(listing.seller).call{value: sellerAmount}("");
        require(ok, "Payout failed");

        emit Purchased(tokenId, listing.seller, msg.sender, msg.value, feeAmount);
    }

    function isListed(uint256 tokenId) external view returns (bool) {
        return listings[tokenId].seller != address(0);
    }
}
