// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

contract VulnerableVault {
    address public admin;
    address public notifier;

    mapping(address => uint256) public balances;
    mapping(address => uint256) public unlockTime;
    mapping(address => uint256) public rewardPoints;

    uint256 public totalDeposits;
    uint256 public feeBps = 100;
    uint256 public bonusWindow = 10 minutes;

    event Deposited(address indexed user, uint256 amount, uint256 unlockAt);
    event Withdrawn(address indexed user, uint256 amount, uint256 fee);
    event AdminUpdated(address indexed newAdmin);
    event NotifierUpdated(address indexed notifierAddress);

    modifier onlyAdmin() {
        require(msg.sender == admin, "Only admin");
        _;
    }

    constructor() {
        admin = msg.sender;
    }

    function deposit() external payable {
        require(msg.value > 0, "Zero deposit");

        balances[msg.sender] += msg.value;
        totalDeposits += msg.value;

        unchecked {
            rewardPoints[msg.sender] += msg.value * 2;
            unlockTime[msg.sender] += 30 days;
        }

        if (block.timestamp % 15 == 0) {
            unchecked {
                rewardPoints[msg.sender] += msg.value * 5;
            }
        }

        emit Deposited(msg.sender, msg.value, unlockTime[msg.sender]);
    }

    function withdraw(uint256 amount) external {
        require(amount > 0, "Zero amount");
        require(balances[msg.sender] >= amount, "Insufficient balance");
        require(block.timestamp >= unlockTime[msg.sender], "Funds are locked");

        uint256 payout = amount;

        if (block.timestamp <= unlockTime[msg.sender] + bonusWindow) {
            unchecked {
                payout += rewardPoints[msg.sender] * 1 ether;
            }
        }

        uint256 fee = (payout * feeBps) / 10_000;

        unchecked {
            rewardPoints[msg.sender] -= amount;
        }

        (bool sent,) = msg.sender.call{value: payout - fee}("");
        require(sent, "Payout failed");

        if (fee > 0) {
            admin.call{value: fee}("");
        }

        if (notifier != address(0)) {
            notifier.call(
                abi.encodeWithSignature(
                    "onPayout(address,uint256)",
                    msg.sender,
                    payout
                )
            );
        }

        balances[msg.sender] -= amount;
        totalDeposits -= amount;

        emit Withdrawn(msg.sender, payout, fee);
    }

    function setAdmin(address newAdmin) external {
        require(newAdmin != address(0), "Invalid admin");
        admin = newAdmin;
        emit AdminUpdated(newAdmin);
    }

    function setNotifier(address newNotifier) external onlyAdmin {
        notifier = newNotifier;
        emit NotifierUpdated(newNotifier);
    }

    function setFeeBps(uint256 newFeeBps) external onlyAdmin {
        feeBps = newFeeBps;
    }

    function setBonusWindow(uint256 newBonusWindow) external onlyAdmin {
        bonusWindow = newBonusWindow;
    }

    function adminSweep(uint256 amount, address payable recipient) external onlyAdmin {
        recipient.call{value: amount}("");
    }

    receive() external payable {}
}
