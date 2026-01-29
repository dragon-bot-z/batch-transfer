// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test, console2} from "forge-std/Test.sol";
import {BatchTransfer} from "../src/BatchTransfer.sol";
import {IERC20} from "forge-std/interfaces/IERC20.sol";
import {IERC721} from "forge-std/interfaces/IERC721.sol";

// Mock ERC20 token for testing
contract MockERC20 is IERC20 {
    string public name = "Mock Token";
    string public symbol = "MOCK";
    uint8 public decimals = 18;
    uint256 public totalSupply;
    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;

    function mint(address to, uint256 amount) external {
        balanceOf[to] += amount;
        totalSupply += amount;
    }

    function approve(address spender, uint256 amount) external returns (bool) {
        allowance[msg.sender][spender] = amount;
        return true;
    }

    function transfer(address to, uint256 amount) external returns (bool) {
        require(balanceOf[msg.sender] >= amount, "Insufficient balance");
        balanceOf[msg.sender] -= amount;
        balanceOf[to] += amount;
        return true;
    }

    function transferFrom(address from, address to, uint256 amount) external returns (bool) {
        require(allowance[from][msg.sender] >= amount, "Insufficient allowance");
        require(balanceOf[from] >= amount, "Insufficient balance");
        allowance[from][msg.sender] -= amount;
        balanceOf[from] -= amount;
        balanceOf[to] += amount;
        return true;
    }
}

// Mock ERC721 token for testing
contract MockERC721 is IERC721 {
    mapping(uint256 => address) public ownerOf;
    mapping(address => mapping(address => bool)) public isApprovedForAll;
    mapping(uint256 => address) public getApproved;

    function mint(address to, uint256 tokenId) external {
        ownerOf[tokenId] = to;
    }

    function balanceOf(address) external pure returns (uint256) {
        return 0; // Simplified for testing
    }

    function safeTransferFrom(address from, address to, uint256 tokenId) external payable {
        _transferFrom(from, to, tokenId);
    }

    function safeTransferFrom(address from, address to, uint256 tokenId, bytes calldata) external payable {
        _transferFrom(from, to, tokenId);
    }

    function transferFrom(address from, address to, uint256 tokenId) external payable {
        _transferFrom(from, to, tokenId);
    }

    function _transferFrom(address from, address to, uint256 tokenId) internal {
        require(ownerOf[tokenId] == from, "Not owner");
        require(
            msg.sender == from || 
            isApprovedForAll[from][msg.sender] || 
            getApproved[tokenId] == msg.sender,
            "Not authorized"
        );
        ownerOf[tokenId] = to;
    }

    function approve(address to, uint256 tokenId) external payable {
        require(ownerOf[tokenId] == msg.sender, "Not owner");
        getApproved[tokenId] = to;
    }

    function setApprovalForAll(address operator, bool approved) external {
        isApprovedForAll[msg.sender][operator] = approved;
    }

    function supportsInterface(bytes4) external pure returns (bool) {
        return true;
    }
}

contract BatchTransferTest is Test {
    BatchTransfer public batcher;
    MockERC20 public token;
    MockERC721 public nft;

    address public alice = makeAddr("alice");
    address public bob = makeAddr("bob");
    address public charlie = makeAddr("charlie");
    address public sender = makeAddr("sender");

    function setUp() public {
        batcher = new BatchTransfer();
        token = new MockERC20();
        nft = new MockERC721();

        // Fund sender
        vm.deal(sender, 100 ether);
        token.mint(sender, 1_000_000 ether);

        // Mint NFTs to sender
        for (uint256 i = 1; i <= 10; i++) {
            nft.mint(sender, i);
        }

        // Approve batcher
        vm.startPrank(sender);
        token.approve(address(batcher), type(uint256).max);
        nft.setApprovalForAll(address(batcher), true);
        vm.stopPrank();
    }

    /*//////////////////////////////////////////////////////////////
                            ETH TESTS
    //////////////////////////////////////////////////////////////*/

    function test_batchSendETH() public {
        address[] memory recipients = new address[](3);
        recipients[0] = alice;
        recipients[1] = bob;
        recipients[2] = charlie;

        uint256[] memory amounts = new uint256[](3);
        amounts[0] = 1 ether;
        amounts[1] = 2 ether;
        amounts[2] = 3 ether;

        vm.prank(sender);
        batcher.batchSendETH{value: 6 ether}(recipients, amounts);

        assertEq(alice.balance, 1 ether);
        assertEq(bob.balance, 2 ether);
        assertEq(charlie.balance, 3 ether);
    }

    function test_batchSendETH_refundsExcess() public {
        address[] memory recipients = new address[](2);
        recipients[0] = alice;
        recipients[1] = bob;

        uint256[] memory amounts = new uint256[](2);
        amounts[0] = 1 ether;
        amounts[1] = 1 ether;

        uint256 senderBalanceBefore = sender.balance;

        vm.prank(sender);
        batcher.batchSendETH{value: 5 ether}(recipients, amounts);

        // Sender should get back 3 ether
        assertEq(sender.balance, senderBalanceBefore - 2 ether);
    }

    function test_batchSendETHEqual() public {
        address[] memory recipients = new address[](3);
        recipients[0] = alice;
        recipients[1] = bob;
        recipients[2] = charlie;

        vm.prank(sender);
        batcher.batchSendETHEqual{value: 9 ether}(recipients);

        assertEq(alice.balance, 3 ether);
        assertEq(bob.balance, 3 ether);
        assertEq(charlie.balance, 3 ether);
    }

    function test_batchSendETHEqual_refundsDust() public {
        address[] memory recipients = new address[](3);
        recipients[0] = alice;
        recipients[1] = bob;
        recipients[2] = charlie;

        uint256 senderBalanceBefore = sender.balance;

        vm.prank(sender);
        batcher.batchSendETHEqual{value: 10 ether}(recipients);

        // Each gets 3.33..., dust of 1 wei returned
        assertEq(alice.balance, 3333333333333333333);
        assertEq(bob.balance, 3333333333333333333);
        assertEq(charlie.balance, 3333333333333333333);
        assertEq(sender.balance, senderBalanceBefore - 9999999999999999999);
    }

    function test_batchSendETH_revertsOnEmptyArray() public {
        address[] memory recipients = new address[](0);
        uint256[] memory amounts = new uint256[](0);

        vm.prank(sender);
        vm.expectRevert(BatchTransfer.EmptyArray.selector);
        batcher.batchSendETH{value: 1 ether}(recipients, amounts);
    }

    function test_batchSendETH_revertsOnMismatch() public {
        address[] memory recipients = new address[](2);
        recipients[0] = alice;
        recipients[1] = bob;

        uint256[] memory amounts = new uint256[](1);
        amounts[0] = 1 ether;

        vm.prank(sender);
        vm.expectRevert(BatchTransfer.ArrayLengthMismatch.selector);
        batcher.batchSendETH{value: 1 ether}(recipients, amounts);
    }

    function test_batchSendETH_revertsOnInsufficientValue() public {
        address[] memory recipients = new address[](2);
        recipients[0] = alice;
        recipients[1] = bob;

        uint256[] memory amounts = new uint256[](2);
        amounts[0] = 1 ether;
        amounts[1] = 1 ether;

        vm.prank(sender);
        // TransferFailed because second transfer runs out of ETH
        vm.expectRevert(BatchTransfer.TransferFailed.selector);
        batcher.batchSendETH{value: 1 ether}(recipients, amounts);
    }

    function test_batchSendETH_revertsOnZeroAddress() public {
        address[] memory recipients = new address[](2);
        recipients[0] = alice;
        recipients[1] = address(0);

        uint256[] memory amounts = new uint256[](2);
        amounts[0] = 1 ether;
        amounts[1] = 1 ether;

        vm.prank(sender);
        vm.expectRevert(BatchTransfer.ZeroAddress.selector);
        batcher.batchSendETH{value: 2 ether}(recipients, amounts);
    }

    /*//////////////////////////////////////////////////////////////
                           ERC20 TESTS
    //////////////////////////////////////////////////////////////*/

    function test_batchSendERC20() public {
        address[] memory recipients = new address[](3);
        recipients[0] = alice;
        recipients[1] = bob;
        recipients[2] = charlie;

        uint256[] memory amounts = new uint256[](3);
        amounts[0] = 100 ether;
        amounts[1] = 200 ether;
        amounts[2] = 300 ether;

        vm.prank(sender);
        batcher.batchSendERC20(address(token), recipients, amounts);

        assertEq(token.balanceOf(alice), 100 ether);
        assertEq(token.balanceOf(bob), 200 ether);
        assertEq(token.balanceOf(charlie), 300 ether);
    }

    function test_batchSendERC20Equal() public {
        address[] memory recipients = new address[](3);
        recipients[0] = alice;
        recipients[1] = bob;
        recipients[2] = charlie;

        vm.prank(sender);
        batcher.batchSendERC20Equal(address(token), recipients, 900 ether);

        assertEq(token.balanceOf(alice), 300 ether);
        assertEq(token.balanceOf(bob), 300 ether);
        assertEq(token.balanceOf(charlie), 300 ether);
    }

    function test_batchSendERC20_revertsOnEmptyArray() public {
        address[] memory recipients = new address[](0);
        uint256[] memory amounts = new uint256[](0);

        vm.prank(sender);
        vm.expectRevert(BatchTransfer.EmptyArray.selector);
        batcher.batchSendERC20(address(token), recipients, amounts);
    }

    /*//////////////////////////////////////////////////////////////
                          ERC721 TESTS
    //////////////////////////////////////////////////////////////*/

    function test_batchSendERC721() public {
        address[] memory recipients = new address[](3);
        recipients[0] = alice;
        recipients[1] = bob;
        recipients[2] = charlie;

        uint256[] memory tokenIds = new uint256[](3);
        tokenIds[0] = 1;
        tokenIds[1] = 2;
        tokenIds[2] = 3;

        vm.prank(sender);
        batcher.batchSendERC721(address(nft), recipients, tokenIds);

        assertEq(nft.ownerOf(1), alice);
        assertEq(nft.ownerOf(2), bob);
        assertEq(nft.ownerOf(3), charlie);
    }

    function test_batchSendERC721ToOne() public {
        uint256[] memory tokenIds = new uint256[](3);
        tokenIds[0] = 1;
        tokenIds[1] = 2;
        tokenIds[2] = 3;

        vm.prank(sender);
        batcher.batchSendERC721ToOne(address(nft), alice, tokenIds);

        assertEq(nft.ownerOf(1), alice);
        assertEq(nft.ownerOf(2), alice);
        assertEq(nft.ownerOf(3), alice);
    }

    function test_batchSendERC721_revertsOnEmptyArray() public {
        address[] memory recipients = new address[](0);
        uint256[] memory tokenIds = new uint256[](0);

        vm.prank(sender);
        vm.expectRevert(BatchTransfer.EmptyArray.selector);
        batcher.batchSendERC721(address(nft), recipients, tokenIds);
    }

    /*//////////////////////////////////////////////////////////////
                          UTILITY TESTS
    //////////////////////////////////////////////////////////////*/

    function test_calculateTotal() public view {
        uint256[] memory amounts = new uint256[](3);
        amounts[0] = 100;
        amounts[1] = 200;
        amounts[2] = 300;

        assertEq(batcher.calculateTotal(amounts), 600);
    }

    /*//////////////////////////////////////////////////////////////
                          FUZZ TESTS
    //////////////////////////////////////////////////////////////*/

    function testFuzz_batchSendETH(uint8 numRecipients, uint96 baseAmount) public {
        vm.assume(numRecipients > 0 && numRecipients <= 50);
        vm.assume(baseAmount > 0 && baseAmount <= 1 ether);

        address[] memory recipients = new address[](numRecipients);
        uint256[] memory amounts = new uint256[](numRecipients);
        uint256 total;

        for (uint256 i; i < numRecipients; i++) {
            recipients[i] = makeAddr(string(abi.encodePacked("recipient", i)));
            amounts[i] = baseAmount;
            total += baseAmount;
        }

        vm.prank(sender);
        batcher.batchSendETH{value: total}(recipients, amounts);

        for (uint256 i; i < numRecipients; i++) {
            assertEq(recipients[i].balance, baseAmount);
        }
    }
}
