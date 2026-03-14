# Agent Portfolio

> 📊 AI 投资组合管理

**Autonomous AI-Powered Portfolio Management for DeFi**

## 为什么需要 Agent Portfolio？

- DeFi 资产分散
- 手动再平衡繁琐
- 收益优化复杂
- 风险管理困难
- 税务计算麻烦

## 功能特性

- ✅ **智能资产配置** - AI 驱动配置建议
- ✅ **自动再平衡** - 定期调整仓位
- ✅ **收益优化** - 自动寻找最佳收益
- ✅ **风险评估** - 实时风险监控
- ✅ **收益报告** - 自动生成 PnL
- ✅ **税务优化** - 税务效率交易

## 快速开始

### 部署合约

```bash
npm install
npm run compile
npm run deploy
```

### 配置 Portfolio

```javascript
const portfolio = await agent.createPortfolio({
    name: "Conservative Growth",
    riskLevel: "medium",
    targetAllocation: {
        ETH: 40,
        USDC: 30,
        WBTC: 20,
        STETH: 10
    },
    rebalanceThreshold: 5, // 5% 偏离触发
    rebalanceFrequency: "weekly"
});
```

### 启动 Agent

```bash
npm run agent
```

## 架构

```
┌──────────────────────────────────────────────────┐
│              Portfolio Agent                     │
│  ┌──────────┐  ┌──────────┐  ┌──────────┐       │
│  │ 资产监控  │  │ AI 分析  │  │ 再平衡   │       │
│  │ (Monitor)│  │ (Analyze)│  │(Rebalance)│      │
│  └──────────┘  └──────────┘  └──────────┘       │
└────────────────────┬─────────────────────────────┘
                     │
                     ▼
┌──────────────────────────────────────────────────┐
│         Portfolio Vault (智能合约)               │
│  ┌──────────┐  ┌──────────┐  ┌──────────┐       │
│  │ 资产存储  │  │ 再平衡   │  │ 收益追踪  │       │
│  └──────────┘  └──────────┘  └──────────┘       │
└────────────────────┬─────────────────────────────┘
                     │
         ┌───────────┼───────────┐
         ▼           ▼           ▼
    ┌─────────┐ ┌─────────┐ ┌─────────┐
    │ Aave    │ │ Lido    │ │Uniswap  │
    │(Lending)│ │(Staking)│ │(LP)     │
    └─────────┘ └─────────┘ └─────────┘
```

## 合约架构

```
contracts/
├── PortfolioVault.sol     # 资金库
├── RebalanceManager.sol   # 再平衡管理
├── YieldOptimizer.sol     # 收益优化
└── RiskManager.sol        # 风险管理
```

## 核心功能

### 1. 创建 Portfolio

```solidity
function createPortfolio(
    string calldata _name,
    address[] calldata _tokens,
    uint256[] calldata _targetWeights,
    uint256 _rebalanceThreshold,
    uint256 _rebalanceFrequency
) external returns (uint256 portfolioId) {
    portfolioId = ++portfolioCounter;
    
    portfolios[portfolioId] = Portfolio({
        id: portfolioId,
        name: _name,
        owner: msg.sender,
        tokens: _tokens,
        targetWeights: _targetWeights,
        rebalanceThreshold: _rebalanceThreshold,
        rebalanceFrequency: _rebalanceFrequency,
        lastRebalance: block.timestamp,
        totalValue: 0,
        active: true
    });
    
    emit PortfolioCreated(portfolioId, _name, msg.sender);
}
```

### 2. 存入资产

```solidity
function deposit(
    uint256 _portfolioId,
    address _token,
    uint256 _amount
) external {
    Portfolio storage portfolio = portfolios[_portfolioId];
    require(portfolio.active, "Portfolio not active");
    
    IERC20(_token).safeTransferFrom(msg.sender, address(this), _amount);
    
    balances[_portfolioId][_token] += _amount;
    
    emit Deposited(_portfolioId, msg.sender, _token, _amount);
}
```

### 3. AI 再平衡建议

```solidity
function getRebalanceRecommendation(
    uint256 _portfolioId
) external view returns (RebalanceAction[] memory) {
    Portfolio storage portfolio = portfolios[_portfolioId];
    
    // 获取当前价值
    uint256[] memory currentValues = getCurrentValues(_portfolioId);
    uint256 totalValue = sum(currentValues);
    
    RebalanceAction[] memory actions = new RebalanceAction[](portfolio.tokens.length);
    
    for (uint256 i = 0; i < portfolio.tokens.length; i++) {
        uint256 currentWeight = (currentValues[i] * 100) / totalValue;
        uint256 targetWeight = portfolio.targetWeights[i];
        
        if (abs(currentWeight - targetWeight) > portfolio.rebalanceThreshold) {
            // 需要再平衡
            actions[i] = RebalanceAction({
                token: portfolio.tokens[i],
                action: currentWeight > targetWeight ? ActionType.SELL : ActionType.BUY,
                amount: calculateAmount(totalValue, currentWeight, targetWeight)
            });
        }
    }
    
    return actions;
}
```

### 4. 执行再平衡

```solidity
function executeRebalance(
    uint256 _portfolioId,
    RebalanceAction[] calldata _actions,
    bytes calldata _signature
) external onlyAgent {
    Portfolio storage portfolio = portfolios[_portfolioId];
    
    require(
        block.timestamp >= portfolio.lastRebalance + portfolio.rebalanceFrequency,
        "Too frequent"
    );
    
    for (uint256 i = 0; i < _actions.length; i++) {
        if (_actions[i].action == ActionType.SELL) {
            _executeSell(_portfolioId, _actions[i]);
        } else {
            _executeBuy(_portfolioId, _actions[i]);
        }
    }
    
    portfolio.lastRebalance = block.timestamp;
    
    emit RebalanceExecuted(_portfolioId, _actions.length);
}
```

## Agent 实现

### 资产监控

```javascript
class PortfolioMonitor {
    async getPortfolioValue(portfolioId) {
        const tokens = await this.getTokens(portfolioId);
        let totalValue = 0;
        
        for (const token of tokens) {
            const balance = await this.getBalance(portfolioId, token);
            const price = await this.getPrice(token);
            totalValue += balance * price;
        }
        
        return totalValue;
    }
    
    async getAllocation(portfolioId) {
        const totalValue = await this.getPortfolioValue(portfolioId);
        const allocations = {};
        
        for (const token of tokens) {
            const balance = await this.getBalance(portfolioId, token);
            const price = await this.getPrice(token);
            allocations[token] = (balance * price) / totalValue;
        }
        
        return allocations;
    }
}
```

### AI 分析

```javascript
class PortfolioAnalyzer {
    async analyze(portfolio, marketData) {
        const prompt = `
Analyze this DeFi portfolio:

Current Allocation:
${JSON.stringify(portfolio.allocation, null, 2)}

Target Allocation:
${JSON.stringify(portfolio.targetAllocation, null, 2)}

Market Conditions:
${JSON.stringify(marketData, null, 2)}

Risk Level: ${portfolio.riskLevel}

Provide recommendations as JSON:
{
    "rebalance": boolean,
    "actions": [
        {
            "token": "ETH",
            "action": "buy" | "sell",
            "amount": number,
            "reason": "explanation"
        }
    ],
    "yieldOptimization": [
        {
            "token": "USDC",
            "protocol": "Aave",
            "apy": number
        }
    ],
    "risks": ["risk1", "risk2"],
    "summary": "overall assessment"
}
`;

        const response = await this.openai.chat.completions.create({
            model: "gpt-4",
            messages: [
                { role: "system", content: "You are a professional DeFi portfolio manager." },
                { role: "user", content: prompt }
            ]
        });

        return JSON.parse(response.choices[0].message.content);
    }
}
```

### 再平衡执行

```javascript
class RebalanceExecutor {
    async execute(portfolioId, actions) {
        const results = [];
        
        for (const action of actions) {
            if (action.action === 'sell') {
                const result = await this.sell(portfolioId, action.token, action.amount);
                results.push(result);
            } else {
                const result = await this.buy(portfolioId, action.token, action.amount);
                results.push(result);
            }
        }
        
        return results;
    }
    
    async sell(portfolioId, token, amount) {
        // 通过 1inch 聚合器执行卖出
        const swap = await this.oneinch.getSwap({
            fromToken: token,
            toToken: 'USDC',
            amount: amount
        });
        
        return await this.executeSwap(swap);
    }
}
```

### 收益优化

```javascript
class YieldOptimizer {
    async findBestYield(token) {
        const protocols = ['Aave', 'Compound', 'Lido', 'RocketPool'];
        const yields = [];
        
        for (const protocol of protocols) {
            const apy = await this.getAPY(protocol, token);
            yields.push({ protocol, apy });
        }
        
        // 返回最高收益
        return yields.sort((a, b) => b.apy - a.apy)[0];
    }
    
    async optimize(portfolioId) {
        const tokens = await this.getTokens(portfolioId);
        
        for (const token of tokens) {
            const best = await this.findBestYield(token);
            const current = await this.getCurrentYield(portfolioId, token);
            
            if (best.apy > current.apy + 0.5) { // 0.5% 阈值
                await this.migrate(portfolioId, token, current.protocol, best.protocol);
            }
        }
    }
}
```

## Agent 主循环

```javascript
class PortfolioAgent {
    async start() {
        while (this.running) {
            for (const portfolioId of this.portfolios) {
                // 1. 获取当前状态
                const portfolio = await this.getPortfolio(portfolioId);
                
                // 2. 获取市场数据
                const marketData = await this.getMarketData();
                
                // 3. AI 分析
                const analysis = await this.analyzer.analyze(portfolio, marketData);
                
                // 4. 执行再平衡
                if (analysis.rebalance) {
                    await this.executor.execute(portfolioId, analysis.actions);
                }
                
                // 5. 收益优化
                await this.optimizer.optimize(portfolioId);
                
                // 6. 更新报告
                await this.updateReport(portfolioId);
            }
            
            await sleep(this.interval);
        }
    }
}
```

## 前端功能

- 📊 Portfolio 概览
- 🔄 再平衡历史
- 💰 收益报告
- ⚙️ 配置管理
- 📈 资产配置图
- 🔔 风险警报

## 技术栈

- **合约**: Solidity + Hardhat
- **Agent**: Node.js + OpenAI
- **DeFi**: Aave/Lido/Uniswap/1inch
- **前端**: Next.js + wagmi

## 黑客松信息

- **赛道**: AI + DeFi
- **创新点**: AI 再平衡 + 自动收益优化
- **演示**: 存入资产 → AI 分析 → 自动再平衡

## 安全机制

- ✅ 资金隔离
- ✅ 再平衡限制
- ✅ 最大滑点
- ✅ 紧急提取
- ✅ 审计

## License

MIT
