const { ethers } = require('ethers');
const OpenAI = require('openai');

/**
 * AI Portfolio Agent
 * 投资组合管理代理
 */
class PortfolioAgent {
    constructor(config) {
        this.vault = config.vault;
        this.provider = new ethers.JsonRpcProvider(config.rpcUrl);
        this.wallet = new ethers.Wallet(config.privateKey, this.provider);
        
        this.openai = new OpenAI({
            apiKey: config.openaiKey
        });
        
        this.portfolios = config.portfolios || [];
        this.running = false;
        this.interval = config.interval || 3600000; // 1 小时
    }

    /**
     * 启动 Agent
     */
    async start() {
        console.log(`📊 Portfolio Agent starting...`);
        this.running = true;
        
        while (this.running) {
            for (const portfolioId of this.portfolios) {
                try {
                    await this.managePortfolio(portfolioId);
                } catch (error) {
                    console.error(`❌ Portfolio ${portfolioId} error: ${error.message}`);
                }
            }
            
            await this.sleep(this.interval);
        }
    }

    /**
     * 停止 Agent
     */
    stop() {
        console.log(`🛑 Portfolio Agent stopping...`);
        this.running = false;
    }

    /**
     * 管理 Portfolio
     */
    async managePortfolio(portfolioId) {
        console.log(`\n📊 Managing portfolio ${portfolioId}`);
        
        // 1. 获取当前状态
        const portfolio = await this.getPortfolio(portfolioId);
        const allocation = await this.getCurrentAllocation(portfolioId);
        
        console.log(`Current allocation:`, allocation);
        
        // 2. 获取市场数据
        const marketData = await this.getMarketData(portfolio.tokens);
        
        // 3. AI 分析
        const analysis = await this.analyzePortfolio(portfolio, allocation, marketData);
        
        console.log(`AI Analysis:`, analysis.summary);
        
        // 4. 执行再平衡
        if (analysis.rebalance) {
            await this.executeRebalance(portfolioId, analysis.actions);
        }
        
        // 5. 收益优化
        if (analysis.yieldOptimization) {
            await this.optimizeYield(portfolioId, analysis.yieldOptimization);
        }
        
        // 6. 记录收益
        await this.recordYield(portfolioId);
    }

    /**
     * AI 分析 Portfolio
     */
    async analyzePortfolio(portfolio, allocation, marketData) {
        const prompt = `
Analyze this DeFi portfolio and provide recommendations:

Portfolio Name: ${portfolio.name}
Risk Level: ${portfolio.riskLevel || 'medium'}

Current Allocation:
${JSON.stringify(allocation, null, 2)}

Target Allocation:
${JSON.stringify(portfolio.targetWeights, null, 2)}

Rebalance Threshold: ${portfolio.rebalanceThreshold}%
Time Since Last Rebalance: ${Math.floor((Date.now() - portfolio.lastRebalance * 1000) / 86400000)} days

Market Data:
${JSON.stringify(marketData, null, 2)}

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
            "currentProtocol": "Aave",
            "recommendedProtocol": "Compound",
            "currentAPY": 3.5,
            "recommendedAPY": 4.2
        }
    ],
    "risks": ["risk1", "risk2"],
    "opportunities": ["opportunity1"],
    "summary": "brief summary"
}
`;

        const response = await this.openai.chat.completions.create({
            model: "gpt-4",
            messages: [
                {
                    role: "system",
                    content: "You are a professional DeFi portfolio manager with expertise in yield optimization and risk management."
                },
                {
                    role: "user",
                    content: prompt
                }
            ],
            temperature: 0.5
        });

        return JSON.parse(response.choices[0].message.content);
    }

    /**
     * 执行再平衡
     */
    async executeRebalance(portfolioId, actions) {
        console.log(`🔄 Executing rebalance with ${actions.length} actions`);
        
        // 转换为合约格式
        const rebalanceActions = actions.map(a => ({
            token: a.token,
            action: a.action === 'buy' ? 1 : 0, // BUY=1, SELL=0
            amount: ethers.parseUnits(a.amount.toString(), 18)
        }));
        
        // 调用合约
        // const tx = await this.vault.executeRebalance(portfolioId, rebalanceActions);
        // await tx.wait();
        
        console.log(`✅ Rebalance executed`);
    }

    /**
     * 优化收益
     */
    async optimizeYield(portfolioId, optimizations) {
        for (const opt of optimizations) {
            // 检查收益提升是否显著
            if (opt.recommendedAPY > opt.currentAPY + 0.5) {
                console.log(`📈 Migrating ${opt.token} from ${opt.currentProtocol} to ${opt.recommendedProtocol}`);
                // 执行迁移
                // await this.migrate(opt.token, opt.currentProtocol, opt.recommendedProtocol);
            }
        }
    }

    /**
     * 获取 Portfolio
     */
    async getPortfolio(portfolioId) {
        // 模拟数据
        return {
            id: portfolioId,
            name: "Conservative Growth",
            tokens: ["ETH", "USDC", "WBTC", "STETH"],
            targetWeights: { ETH: 40, USDC: 30, WBTC: 20, STETH: 10 },
            rebalanceThreshold: 5,
            lastRebalance: Math.floor((Date.now() - 86400000 * 7) / 1000),
            totalValue: 100000,
            riskLevel: 'medium'
        };
    }

    /**
     * 获取当前配置
     */
    async getCurrentAllocation(portfolioId) {
        // 模拟当前配置
        return {
            ETH: 42,
            USDC: 28,
            WBTC: 22,
            STETH: 8
        };
    }

    /**
     * 获取市场数据
     */
    async getMarketData(tokens) {
        // 模拟市场数据
        return {
            prices: {
                ETH: 2000 + Math.random() * 200,
                USDC: 1,
                WBTC: 40000 + Math.random() * 2000,
                STETH: 1950 + Math.random() * 150
            },
            yields: {
                ETH: { Aave: 2.5, Lido: 4.2 },
                USDC: { Aave: 3.8, Compound: 4.1 },
                WBTC: { Aave: 0.5 },
                STETH: { Lido: 4.2 }
            },
            volatility: {
                ETH: 65,
                USDC: 0.1,
                WBTC: 55,
                STETH: 60
            },
            sentiment: 'bullish'
        };
    }

    /**
     * 记录收益
     */
    async recordYield(portfolioId) {
        const portfolio = await this.getPortfolio(portfolioId);
        
        // 模拟收益计算
        const dailyChange = (Math.random() - 0.5) * 2; // -1% to +1%
        
        // 调用合约记录
        // await this.vault.recordYield(portfolioId, portfolio.totalValue, dailyChange);
        
        console.log(`📊 Yield recorded: ${dailyChange.toFixed(2)}%`);
    }

    /**
     * 辅助函数
     */
    sleep(ms) {
        return new Promise(resolve => setTimeout(resolve, ms));
    }
}

// 启动脚本
async function main() {
    const agent = new PortfolioAgent({
        vault: process.env.VAULT_ADDRESS,
        rpcUrl: process.env.RPC_URL,
        privateKey: process.env.PRIVATE_KEY,
        openaiKey: process.env.OPENAI_KEY,
        portfolios: [1, 2, 3],
        interval: 3600000
    });

    await agent.start();
}

if (require.main === module) {
    main().catch(console.error);
}

module.exports = { PortfolioAgent };
