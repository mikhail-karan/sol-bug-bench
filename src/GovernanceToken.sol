// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";

contract GovernanceToken is ERC20 {
    mapping(address => bool) public blacklisted;

    constructor() ERC20("Governance Token", "GOV") {
        _mint(msg.sender, 1_000_000 * 10 ** decimals());
    }

    function mint(address to, uint256 amount) external {
        _mint(to, amount);
    }

    function updateUserStatus(address user, bool isBlacklisted) external {
        blacklisted[user] = isBlacklisted;
    }

    function _update(address from, address to, uint256 value) internal override {
        if (from != address(0) && blacklisted[from]) revert("Sender is blacklisted");
        if (to != address(0) && blacklisted[to]) revert("Recipient is blacklisted");
        super._update(from, to, value);
    }
}

contract GroupStaking {
    struct Group {
        uint256 id;
        uint256 totalAmount;
        address owner;
        address[] members;
        uint256[] weights;
        bool exists;
    }

    GovernanceToken public immutable token;
    uint256 private nextGroupId;
    mapping(uint256 => Group) private groups;

    constructor(address tokenAddress) {
        token = GovernanceToken(tokenAddress);
        nextGroupId = 1;
    }

    function createStakingGroup(address[] memory members, uint256[] memory weights)
        external
        returns (uint256 groupId)
    {
        require(members.length > 0, "Empty members list");
        require(members.length == weights.length, "Members and weights length mismatch");

        uint256 weightSum;
        for (uint256 i = 0; i < weights.length; i++) {
            weightSum += weights[i];
        }
        require(weightSum == 100, "Weights must sum to 100");

        groupId = nextGroupId++;
        groups[groupId] = Group({
            id: groupId,
            totalAmount: 0,
            owner: msg.sender,
            members: members,
            weights: weights,
            exists: true
        });
    }

    function stakeToGroup(uint256 groupId, uint256 amount) external {
        Group storage group = groups[groupId];
        require(group.exists, "Group does not exist");

        token.transferFrom(msg.sender, address(this), amount);
        group.totalAmount += amount;
    }

    function withdrawFromGroup(uint256 groupId, uint256 amount) external {
        Group storage group = groups[groupId];
        require(group.exists, "Group does not exist");
        require(group.totalAmount >= amount, "Insufficient group balance");
        require(msg.sender == group.owner, "Not the group owner");

        group.totalAmount -= amount;

        uint256 distributed;
        uint256 lastIndex = group.members.length - 1;
        for (uint256 i = 0; i < group.members.length; i++) {
            uint256 memberShare;
            if (i == lastIndex) {
                memberShare = amount - distributed;
            } else {
                memberShare = (amount * group.weights[i]) / 100;
                distributed += memberShare;
            }

            token.transfer(group.members[i], memberShare);
        }
    }

    function getGroupInfo(uint256 groupId)
        external
        view
        returns (
            uint256 id,
            uint256 totalAmount,
            address[] memory members,
            uint256[] memory weights
        )
    {
        Group storage group = groups[groupId];
        require(group.exists, "Group does not exist");
        return (group.id, group.totalAmount, group.members, group.weights);
    }

    function isMemberOfGroup(uint256 groupId, address user) external view returns (bool) {
        Group storage group = groups[groupId];
        if (!group.exists) return false;

        for (uint256 i = 0; i < group.members.length; i++) {
            if (group.members[i] == user) {
                return true;
            }
        }

        return false;
    }
}
