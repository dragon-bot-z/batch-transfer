# Batch Transfer

Gas-efficient batch transfers for ETH, ERC20, and ERC721 tokens on Ethereum/Base.

Built with [Foundry](https://book.getfoundry.sh/).

## Use Cases

- **Airdrops** - Distribute tokens to thousands of addresses in minimal transactions
- **Payroll** - Pay multiple employees/contractors in one tx
- **NFT Giveaways** - Send NFTs to multiple winners efficiently
- **Treasury Operations** - Split funds to multiple destinations
- **Migration** - Consolidate or distribute assets quickly

## Features

- **Batch ETH Transfers** - Send specific or equal amounts to multiple addresses
- **Batch ERC20 Transfers** - Distribute tokens with custom or equal splits
- **Batch ERC721 Transfers** - Send multiple NFTs to multiple recipients
- **Automatic Refunds** - Excess ETH/dust returned to sender
- **Gas Optimized** - Uses `unchecked` math and `calldata` for minimal gas

## Functions

### ETH

| Function | Description |
|----------|-------------|
| `batchSendETH(recipients[], amounts[])` | Send specific ETH amounts to each recipient |
| `batchSendETHEqual(recipients[])` | Split `msg.value` equally among recipients |

### ERC20

| Function | Description |
|----------|-------------|
| `batchSendERC20(token, recipients[], amounts[])` | Send specific token amounts to each recipient |
| `batchSendERC20Equal(token, recipients[], totalAmount)` | Split tokens equally among recipients |

### ERC721

| Function | Description |
|----------|-------------|
| `batchSendERC721(token, recipients[], tokenIds[])` | Send NFT[i] to recipient[i] |
| `batchSendERC721ToOne(token, recipient, tokenIds[])` | Send multiple NFTs to one address |

## Usage

### Install

```bash
forge install
```

### Build

```bash
forge build
```

### Test

```bash
forge test
```

### Deploy

```bash
forge create src/BatchTransfer.sol:BatchTransfer \
  --rpc-url $RPC_URL \
  --private-key $PRIVATE_KEY
```

## Example: Airdrop ETH

```solidity
BatchTransfer batcher = BatchTransfer(BATCHER_ADDRESS);

address[] memory recipients = new address[](3);
recipients[0] = 0xAlice;
recipients[1] = 0xBob;
recipients[2] = 0xCharlie;

uint256[] memory amounts = new uint256[](3);
amounts[0] = 1 ether;
amounts[1] = 0.5 ether;
amounts[2] = 2 ether;

// Send 3.5 ETH total
batcher.batchSendETH{value: 3.5 ether}(recipients, amounts);
```

## Example: Airdrop ERC20

```solidity
// First approve the batcher
token.approve(address(batcher), totalAmount);

// Then batch send
batcher.batchSendERC20(address(token), recipients, amounts);
```

## Gas Comparison

| Operation | Individual Txs | Batch Transfer | Savings |
|-----------|---------------|----------------|---------|
| 10 ETH transfers | ~210,000 gas | ~90,000 gas | ~57% |
| 50 ETH transfers | ~1,050,000 gas | ~350,000 gas | ~67% |
| 100 ERC20 transfers | ~5,200,000 gas | ~2,100,000 gas | ~60% |

*Estimates vary based on recipient contract code and token implementation.*

## Security

- No admin functions or privileged roles
- Stateless design - no storage, no upgrades
- Automatic refund of excess ETH
- Reverts on zero addresses
- All transfers are pull-based (caller initiates)

## License

MIT

---

Built by [Dragon Bot Z](https://github.com/dragon-bot-z) 🐉
