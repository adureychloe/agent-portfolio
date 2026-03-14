// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/AccessControl.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import "@openzeppelin/contracts/utils/Counters.sol";

/**
 * @title PortfolioVault
 * @dev AI 投资组合管理
 */
contract PortfolioVault is AccessControl {
    using SafeERC20 for IERC20;
    using Counters for Counters.Counter;

    bytes32 public constant AGENT_ROLE = keccak256("AGENT_ROLE");
    bytes32 public constant ADMIN_ROLE = keccak256("ADMIN_ROLE");

    // 操作类型
    enum ActionType {
        BUY,
        SELL,
        STAKE,
        UNSTAKE
    }

    // Portfolio 结构
    struct Portfolio {
        uint256 id;
        string name;
        address owner;
        address[] tokens;
        uint256[] targetWeights;  // 基点 (10000 = 100%)
        uint256 rebalanceThreshold; // 基点
        uint256 rebalanceFrequency; // 秒
        uint256 lastRebalance;
        uint256 totalValue;
        bool active;
        uint256 createdAt;
    }

    // 再平衡操作
    struct RebalanceAction {
        address token;
        ActionType action;
        uint256 amount;
    }

    // 收益记录
    struct YieldRecord {
        uint256 timestamp;
        uint256 totalValue;
        int256 dailyChange;
        int256 cumulativeChange;
    }

    // 状态变量
    mapping(uint256 => Portfolio) public portfolios;
    mapping(uint256 => mapping(address => uint256)) public balances;
    mapping(address => uint256[]) public userPortfolios;
    mapping(uint256 => YieldRecord[]) public yieldHistory;

    Counters.Counter private _portfolioId;

    uint256 public constant MAX_TOKENS = 10;
    uint256 public constant MIN_REBALANCE_INTERVAL = 1 hours;

    // 事件
    event PortfolioCreated(uint256 indexed portfolioId, string name, address owner);
    event Deposited(uint256 indexed portfolioId, address token, uint256 amount);
    event Withdrawn(uint256 indexed portfolioId, address token, uint256 amount);
    event RebalanceExecuted(uint256 indexed portfolioId, uint256 actionCount);
    event YieldRecorded(uint256 indexed portfolioId, uint256 totalValue, int256 change);

    constructor(address _admin) {
        _grantRole(DEFAULT_ADMIN_ROLE, _admin);
        _grantRole(ADMIN_ROLE, _admin);
        _grantRole(AGENT_ROLE, _admin);
    }

    /**
     * @dev 创建 Portfolio
     */
    function createPortfolio(
        string calldata _name,
        address[] calldata _tokens,
        uint256[] calldata _targetWeights,
        uint256 _rebalanceThreshold,
        uint256 _rebalanceFrequency
    ) external returns (uint256) {
        require(_tokens.length <= MAX_TOKENS, "Too many tokens");
        require(_tokens.length == _targetWeights.length, "Length mismatch");
        require(_rebalanceFrequency >= MIN_REBALANCE_INTERVAL, "Frequency too low");

        // 验证权重总和 = 100%
        uint256 totalWeight;
        for (uint256 i = 0; i < _targetWeights.length; i++) {
            totalWeight += _targetWeights[i];
        }
        require(totalWeight == 10000, "Weights must sum to 100%");

        _portfolioId.increment();
        uint256 portfolioId = _portfolioId.current();

        portfolios[portfolioId] = Portfolio({
            id: portfolioId,
            name: _name,
            owner: msg.sender,
            tokens: _tokens,
            targetWeights: _targetWeights,
            rebalanceThreshold: _rebalanceThreshold,
            rebalanceFrequency: _rebalanceFrequency,
            lastRebalance: 0,
            totalValue: 0,
            active: true,
            createdAt: block.timestamp
        });

        userPortfolios[msg.sender].push(portfolioId);

        emit PortfolioCreated(portfolioId, _name, msg.sender);

        return portfolioId;
    }

    /**
     * @dev 存入资产
     */
    function deposit(
        uint256 _portfolioId,
        address _token,
        uint256 _amount
    ) external {
        Portfolio storage portfolio = portfolios[_portfolioId];
        require(portfolio.active, "Portfolio not active");
        require(isTokenInPortfolio(_portfolioId, _token), "Token not in portfolio");

        IERC20(_token).safeTransferFrom(msg.sender, address(this), _amount);
        balances[_portfolioId][_token] += _amount;

        emit Deposited(_portfolioId, _token, _amount);
    }

    /**
     * @dev 提取资产
     */
    function withdraw(
        uint256 _portfolioId,
        address _token,
        uint256 _amount
    ) external {
        Portfolio storage portfolio = portfolios[_portfolioId];
        require(portfolio.owner == msg.sender, "Not owner");
        require(balances[_portfolioId][_token] >= _amount, "Insufficient balance");

        balances[_portfolioId][_token] -= _amount;
        IERC20(_token).safeTransfer(msg.sender, _amount);

        emit Withdrawn(_portfolioId, _token, _amount);
    }

    /**
     * @dev 执行再平衡
     */
    function executeRebalance(
        uint256 _portfolioId,
        RebalanceAction[] calldata _actions
    ) external onlyRole(AGENT_ROLE) {
        Portfolio storage portfolio = portfolios[_portfolioId];
        require(portfolio.active, "Portfolio not active");
        require(
            block.timestamp >= portfolio.lastRebalance + portfolio.rebalanceFrequency,
            "Too frequent"
        );

        for (uint256 i = 0; i < _actions.length; i++) {
            RebalanceAction calldata action = _actions[i];
            
            if (action.action == ActionType.SELL) {
                _executeSell(_portfolioId, action.token, action.amount);
            } else if (action.action == ActionType.BUY) {
                _executeBuy(_portfolioId, action.token, action.amount);
            }
        }

        portfolio.lastRebalance = block.timestamp;

        emit RebalanceExecuted(_portfolioId, _actions.length);
    }

    /**
     * @dev 执行卖出（内部）
     */
    function _executeSell(
        uint256 _portfolioId,
        address _token,
        uint256 _amount
    ) internal {
        require(balances[_portfolioId][_token] >= _amount, "Insufficient balance");
        
        // 简化实现，实际需要集成 DEX
        balances[_portfolioId][_token] -= _amount;
        // IERC20(_token).approve(dexRouter, _amount);
        // DEX.swap(_token, USDC, _amount);
    }

    /**
     * @dev 执行买入（内部）
     */
    function _executeBuy(
        uint256 _portfolioId,
        address _token,
        uint256 _amount
    ) internal {
        // 简化实现，实际需要集成 DEX
        balances[_portfolioId][_token] += _amount;
    }

    /**
     * @dev 记录收益
     */
    function recordYield(
        uint256 _portfolioId,
        uint256 _totalValue,
        int256 _dailyChange
    ) external onlyRole(AGENT_ROLE) {
        Portfolio storage portfolio = portfolios[_portfolioId];
        
        int256 cumulative = yieldHistory[_portfolioId].length > 0
            ? yieldHistory[_portfolioId][yieldHistory[_portfolioId].length - 1].cumulativeChange + _dailyChange
            : _dailyChange;

        yieldHistory[_portfolioId].push(YieldRecord({
            timestamp: block.timestamp,
            totalValue: _totalValue,
            dailyChange: _dailyChange,
            cumulativeChange: cumulative
        }));

        portfolio.totalValue = _totalValue;

        emit YieldRecorded(_portfolioId, _totalValue, _dailyChange);
    }

    /**
     * @dev 检查代币是否在 Portfolio 中
     */
    function isTokenInPortfolio(
        uint256 _portfolioId,
        address _token
    ) public view returns (bool) {
        Portfolio storage portfolio = portfolios[_portfolioId];
        for (uint256 i = 0; i < portfolio.tokens.length; i++) {
            if (portfolio.tokens[i] == _token) {
                return true;
            }
        }
        return false;
    }

    /**
     * @dev 获取 Portfolio 信息
     */
    function getPortfolio(uint256 _portfolioId) external view returns (Portfolio memory) {
        return portfolios[_portfolioId];
    }

    /**
     * @dev 获取用户 Portfolios
     */
    function getUserPortfolios(address _user) external view returns (uint256[] memory) {
        return userPortfolios[_user];
    }

    /**
     * @dev 获取收益历史
     */
    function getYieldHistory(uint256 _portfolioId) external view returns (YieldRecord[] memory) {
        return yieldHistory[_portfolioId];
    }

    /**
     * @dev 获取当前配置
     */
    function getCurrentAllocation(uint256 _portfolioId)
        external
        view
        returns (address[] memory tokens, uint256[] memory weights)
    {
        Portfolio storage portfolio = portfolios[_portfolioId];
        tokens = portfolio.tokens;
        weights = new uint256[](tokens.length);

        uint256 totalValue;
        for (uint256 i = 0; i < tokens.length; i++) {
            // 简化：假设 balances 直接是价值
            totalValue += balances[_portfolioId][tokens[i]];
        }

        if (totalValue > 0) {
            for (uint256 i = 0; i < tokens.length; i++) {
                weights[i] = (balances[_portfolioId][tokens[i]] * 10000) / totalValue;
            }
        }

        return (tokens, weights);
    }

    // 管理函数
    function updateTargetWeights(
        uint256 _portfolioId,
        uint256[] calldata _newWeights
    ) external {
        Portfolio storage portfolio = portfolios[_portfolioId];
        require(portfolio.owner == msg.sender, "Not owner");
        require(_newWeights.length == portfolio.tokens.length, "Length mismatch");

        uint256 total;
        for (uint256 i = 0; i < _newWeights.length; i++) {
            total += _newWeights[i];
        }
        require(total == 10000, "Weights must sum to 100%");

        portfolio.targetWeights = _newWeights;
    }

    function deactivatePortfolio(uint256 _portfolioId) external {
        Portfolio storage portfolio = portfolios[_portfolioId];
        require(
            portfolio.owner == msg.sender || hasRole(ADMIN_ROLE, msg.sender),
            "Not authorized"
        );
        portfolio.active = false;
    }
}
