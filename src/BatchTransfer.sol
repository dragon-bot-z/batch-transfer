// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {IERC20} from "forge-std/interfaces/IERC20.sol";
import {IERC721} from "forge-std/interfaces/IERC721.sol";

/**
 * @title BatchTransfer
 * @notice Gas-efficient batch transfers for ETH, ERC20, and ERC721 tokens
 * @dev Useful for airdrops, payroll, NFT distributions, and multi-recipient transfers
 * @author Dragon Bot Z (github.com/dragon-bot-z)
 */
contract BatchTransfer {
    /*//////////////////////////////////////////////////////////////
                                 ERRORS
    //////////////////////////////////////////////////////////////*/

    error ArrayLengthMismatch();
    error EmptyArray();
    error InsufficientValue();
    error TransferFailed();
    error ZeroAddress();

    /*//////////////////////////////////////////////////////////////
                                 EVENTS
    //////////////////////////////////////////////////////////////*/

    event BatchETHTransfer(address indexed sender, uint256 totalAmount, uint256 recipientCount);
    event BatchERC20Transfer(address indexed token, address indexed sender, uint256 totalAmount, uint256 recipientCount);
    event BatchERC721Transfer(address indexed token, address indexed sender, uint256 tokenCount);

    /*//////////////////////////////////////////////////////////////
                            ETH TRANSFERS
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Send ETH to multiple recipients with specific amounts
     * @param recipients Array of recipient addresses
     * @param amounts Array of ETH amounts (in wei) for each recipient
     */
    function batchSendETH(
        address[] calldata recipients,
        uint256[] calldata amounts
    ) external payable {
        uint256 length = recipients.length;
        if (length == 0) revert EmptyArray();
        if (length != amounts.length) revert ArrayLengthMismatch();

        uint256 totalSent;
        for (uint256 i; i < length;) {
            address recipient = recipients[i];
            uint256 amount = amounts[i];
            
            if (recipient == address(0)) revert ZeroAddress();
            
            totalSent += amount;
            
            (bool success,) = recipient.call{value: amount}("");
            if (!success) revert TransferFailed();
            
            unchecked { ++i; }
        }
        
        if (totalSent > msg.value) revert InsufficientValue();
        
        // Refund excess ETH
        uint256 excess = msg.value - totalSent;
        if (excess > 0) {
            (bool refundSuccess,) = msg.sender.call{value: excess}("");
            if (!refundSuccess) revert TransferFailed();
        }
        
        emit BatchETHTransfer(msg.sender, totalSent, length);
    }

    /**
     * @notice Send equal amounts of ETH to multiple recipients
     * @param recipients Array of recipient addresses
     * @dev msg.value is split equally among all recipients
     */
    function batchSendETHEqual(address[] calldata recipients) external payable {
        uint256 length = recipients.length;
        if (length == 0) revert EmptyArray();
        
        uint256 amountPerRecipient = msg.value / length;
        if (amountPerRecipient == 0) revert InsufficientValue();
        
        for (uint256 i; i < length;) {
            address recipient = recipients[i];
            if (recipient == address(0)) revert ZeroAddress();
            
            (bool success,) = recipient.call{value: amountPerRecipient}("");
            if (!success) revert TransferFailed();
            
            unchecked { ++i; }
        }
        
        // Refund dust (remainder from division)
        uint256 dust = msg.value - (amountPerRecipient * length);
        if (dust > 0) {
            (bool refundSuccess,) = msg.sender.call{value: dust}("");
            if (!refundSuccess) revert TransferFailed();
        }
        
        emit BatchETHTransfer(msg.sender, amountPerRecipient * length, length);
    }

    /*//////////////////////////////////////////////////////////////
                           ERC20 TRANSFERS
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Send ERC20 tokens to multiple recipients with specific amounts
     * @param token ERC20 token contract address
     * @param recipients Array of recipient addresses
     * @param amounts Array of token amounts for each recipient
     * @dev Requires prior approval for total amount
     */
    function batchSendERC20(
        address token,
        address[] calldata recipients,
        uint256[] calldata amounts
    ) external {
        uint256 length = recipients.length;
        if (length == 0) revert EmptyArray();
        if (length != amounts.length) revert ArrayLengthMismatch();

        uint256 totalSent;
        for (uint256 i; i < length;) {
            address recipient = recipients[i];
            uint256 amount = amounts[i];
            
            if (recipient == address(0)) revert ZeroAddress();
            
            totalSent += amount;
            
            bool success = IERC20(token).transferFrom(msg.sender, recipient, amount);
            if (!success) revert TransferFailed();
            
            unchecked { ++i; }
        }
        
        emit BatchERC20Transfer(token, msg.sender, totalSent, length);
    }

    /**
     * @notice Send equal amounts of ERC20 tokens to multiple recipients
     * @param token ERC20 token contract address
     * @param recipients Array of recipient addresses
     * @param totalAmount Total amount to distribute equally
     * @dev Requires prior approval for totalAmount
     */
    function batchSendERC20Equal(
        address token,
        address[] calldata recipients,
        uint256 totalAmount
    ) external {
        uint256 length = recipients.length;
        if (length == 0) revert EmptyArray();
        
        uint256 amountPerRecipient = totalAmount / length;
        if (amountPerRecipient == 0) revert InsufficientValue();
        
        // Only transfer what will actually be distributed (no dust)
        uint256 actualTotal = amountPerRecipient * length;
        
        for (uint256 i; i < length;) {
            address recipient = recipients[i];
            if (recipient == address(0)) revert ZeroAddress();
            
            bool success = IERC20(token).transferFrom(msg.sender, recipient, amountPerRecipient);
            if (!success) revert TransferFailed();
            
            unchecked { ++i; }
        }
        
        emit BatchERC20Transfer(token, msg.sender, actualTotal, length);
    }

    /*//////////////////////////////////////////////////////////////
                           ERC721 TRANSFERS
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Send multiple ERC721 tokens to multiple recipients (1:1 mapping)
     * @param token ERC721 token contract address
     * @param recipients Array of recipient addresses
     * @param tokenIds Array of token IDs to transfer
     * @dev Each recipient[i] receives tokenId[i]. Requires prior approval.
     */
    function batchSendERC721(
        address token,
        address[] calldata recipients,
        uint256[] calldata tokenIds
    ) external {
        uint256 length = recipients.length;
        if (length == 0) revert EmptyArray();
        if (length != tokenIds.length) revert ArrayLengthMismatch();

        for (uint256 i; i < length;) {
            address recipient = recipients[i];
            if (recipient == address(0)) revert ZeroAddress();
            
            IERC721(token).transferFrom(msg.sender, recipient, tokenIds[i]);
            
            unchecked { ++i; }
        }
        
        emit BatchERC721Transfer(token, msg.sender, length);
    }

    /**
     * @notice Send multiple ERC721 tokens to a single recipient
     * @param token ERC721 token contract address
     * @param recipient Single recipient address
     * @param tokenIds Array of token IDs to transfer
     * @dev Useful for consolidating NFTs. Requires prior approval.
     */
    function batchSendERC721ToOne(
        address token,
        address recipient,
        uint256[] calldata tokenIds
    ) external {
        uint256 length = tokenIds.length;
        if (length == 0) revert EmptyArray();
        if (recipient == address(0)) revert ZeroAddress();

        for (uint256 i; i < length;) {
            IERC721(token).transferFrom(msg.sender, recipient, tokenIds[i]);
            unchecked { ++i; }
        }
        
        emit BatchERC721Transfer(token, msg.sender, length);
    }

    /*//////////////////////////////////////////////////////////////
                              UTILITIES
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Calculate total amount needed for a batch transfer
     * @param amounts Array of amounts
     * @return total Sum of all amounts
     */
    function calculateTotal(uint256[] calldata amounts) external pure returns (uint256 total) {
        uint256 length = amounts.length;
        for (uint256 i; i < length;) {
            total += amounts[i];
            unchecked { ++i; }
        }
    }
}
