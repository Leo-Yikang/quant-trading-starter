#import "../template.typ": *

// 第 13 章：多标的与组合

= 多标的与组合

单标的是研究 *单个策略* 的好工具。但实盘资金要分散——鸡蛋不能放一个篮子里。这章把双均线扩展到 *多标的*，并讨论*组合权重*、*相关性*、*再平衡频率*。

== 为什么要做组合

三个理由：

+ *分散风险*：单一标的黑天鹅（如 2020 年 3 月 SPY 单日 -12%）*不致命*。
+ *降低回撤*：相关度低的资产*轮流*上涨，组合曲线更平滑。
+ *多策略叠加*：趋势 + 均值反转 + 套利，*互相抵消*震荡市风险。

*工程挑战*：多标的的回测要处理 *数据对齐*、*仓位总和*、*再平衡*。

== 第一个组合：等权轮动

最朴素的多标的策略：*在多只 ETF 上同时跑双均线，按信号等权配置*。

```python
import pandas as pd
import yfinance as yf
import quant_starter as qs

UNIVERSE = ["SPY", "QQQ", "TLT", "GLD", "IWM"]

def load_many(symbols, start):
    data = {}
    for s in symbols:
        df = qs.load_real_data(s, start, None)
        data[s] = df["close"]
    return pd.DataFrame(data)

prices = load_many(UNIVERSE, "2010-01-01")
print(prices.tail())
prices = prices.dropna(how="any")  # 对齐到共同日期
```

*`dropna(how="any")`*：把"任何一天有缺失"的行扔掉。*对 ETF* 几乎不会丢数据。

== 计算每个标的的"权重"

每个标的跑双均线，给一个 0/1 信号：

```python
def signal_ma(close, fast=20, slow=60):
    ma_f = close.rolling(fast).mean()
    ma_s = close.rolling(slow).mean()
    return (ma_f > ma_s).fillna(False).astype(int)

signals = pd.DataFrame({
    s: signal_ma(prices[s]) for s in UNIVERSE
})
```

*等权组合*：把每只的 0/1 *归一化* 到总和 = 1：

```python
weight = signals.div(signals.sum(axis=1), axis=0).fillna(0.0)
```

*逻辑*：今天 SPY/QQQ 都是 1，TLT/GLD/IWM 都是 0，权重 = `[0.5, 0.5, 0, 0, 0]`。今天只有 SPY 是 1，权重 = `[1.0, 0, 0, 0, 0]`。今天全部是 0，权重 = 0（即"全空仓"）。

*注意*：`fillna(0.0)` 处理"全 0 那天"——分母为 0 时 pandas 会出 NaN。

== 算组合收益

```python
returns = prices.pct_change().fillna(0.0)
# weight 是 *今天的* 持仓，所以乘以 *今天的* 收益
port_ret = (weight.shift(1) * returns).sum(axis=1).fillna(0.0)
# ↑ shift(1)：避免 lookahead
```

*关键*：`weight.shift(1)`。权重是基于 *昨日收盘* 算出来的，*今天* 开盘才能用。这是*多标的版本*的"延迟一天"——和单标的完全一样。

== 累计曲线和指标

```python
port_equity = (1 + port_ret).cumprod()
print("Annual return:", port_equity.iloc[-1] ** (252 / len(port_ret)) - 1)
print("Sharpe:       ", port_ret.mean() / port_ret.std() * (252 ** 0.5))
print("Max DD:       ", (port_equity / port_equity.cummax() - 1).min())
```

*和单标的的代码* 几乎一样——多标的回测*没*那么复杂。

== 不同再平衡频率

*日度再平衡* 上面已经实现——每天按当天信号调整权重。问题是：

+ 每天 *可能不调*——比如连续 10 天 SPY 都是 1，权重不变，没有"再平衡交易"。
+ 实际调仓只在 *权重发生变化* 时发生，*和组合权重总和 = 1* 的约束自动一致。

*月度再平衡*：每月最后一个交易日，按*当月*信号把权重归一化到 1。

```python
monthly_weight = weight.resample("M").last()
monthly_ret    = returns.resample("M").apply(lambda x: (1 + x).prod() - 1)
port_ret_m     = (monthly_weight.shift(1) * monthly_ret).sum(axis=1)
```

*优劣*：

+ 日度：信号反应快，但*频繁*调整（虽然权重不变就没有真实交易）。
+ 月度：交易频率固定，但*错过*月中转折。
+ 季度 / 年度：换手低但信号滞后。

*对趋势策略*，月度再平衡是常见选择——换手和反应速度的折衷。

== 相关性：选哪些标的

*5 只 ETF* 选哪 5 只？最简单的标准：*彼此相关性低*。

```python
import seaborn as sns
import matplotlib.pyplot as plt

corr = returns.corr()
sns.heatmap(corr, annot=True, cmap="RdYlGn", center=0,
            vmin=-1, vmax=1, square=True, cbar_kws={"shrink": 0.8})
plt.title("Correlation matrix — daily returns")
plt.tight_layout()
plt.savefig("output/correlation.png", dpi=150)
```

*典型相关矩阵*（2010-2024）：

#table(
  columns: (auto, auto, auto, auto, auto, auto),
  align: (left, center, center, center, center, center),
  stroke: 0.4pt + gray,
  table.header([], [*SPY*], [*QQQ*], [*TLT*], [*GLD*], [*IWM*]),
  [*SPY*],  [1.00], [0.92], [-0.30], [0.05], [0.88],
  [*QQQ*],  [0.92], [1.00], [-0.32], [0.04], [0.80],
  [*TLT*],  [-0.30], [-0.32], [1.00], [0.25], [-0.30],
  [*GLD*],  [0.05], [0.04], [0.25], [1.00], [0.10],
  [*IWM*],  [0.88], [0.80], [-0.30], [0.10], [1.00],
)

*观察*：

+ SPY/QQQ/IWM 三者高度相关（都是股票）——同时持有意义不大。
+ TLT（美债）和股票 *负相关*——是天然的"风险对冲"。
+ GLD（黄金）和股票*弱正相关*——*独立* 性最强。

*经验组合*：股票 + 债券 + 黄金，*不* 同类多配。

#note[
  选 ETF 而不是选个股：*个股* 之间相关性受行业、风格、动量影响，*高维* 相关矩阵常常不稳定；*ETF* 是 *行业 / 资产* 的代表，相关性*长期* 稳定。
]

== 风险平价（Risk Parity）：不等权的进阶

*等权* 假设每个标的 *波动率相同*。但 SPY 波动 15%、TLT 波动 7%——等权会让 *TLT 风险不足、SPY 风险过大*。

*风险平价*：让每个标的 *对组合波动率的贡献* 相等。

```python
# 简化：按 *波动率倒数* 加权
vol  = returns.rolling(60).std() * (252 ** 0.5)   # 年化波动
inv_vol = 1.0 / vol
weights = inv_vol.div(inv_vol.sum(axis=1), axis=0)
```

*这一步只是入门*。真正的 risk parity 用 *协方差矩阵* 和 *迭代*，代码长得多，但对*中低频 ETF 组合*，这个 *倒数加权* 近似已经够用。

== 风险预算（Risk Budgeting）：更精细

*风险平价* 让每个标的贡献*相同*风险。*风险预算*让你*自己定*：股票贡献 60% 风险、债券贡献 30%、黄金 10%。

```python
target_risk = pd.Series({"SPY": 0.6, "TLT": 0.3, "GLD": 0.1})
# 用 inverse-vol scaling
weights = (target_risk * inv_vol).div((target_risk * inv_vol).sum(axis=1), axis=0)
```

*含义*：让波动大的资产权重*低*，波动小的资产权重*高*，最终组合*风险贡献* 接近 60/30/10。

#tip[
  *风险预算* 听起来高大上，本质是"我有 100 万，我想 60% 暴露在股票 beta 上、30% 在久期、10% 在商品"——*你* 决定，*算法* 帮你折算成权重。
]

== 一个最小可用的组合回测框架

把所有上面的拼起来：

```python
def run_portfolio(symbols, start, fast=20, slow=60):
    prices = load_many(symbols, start).dropna(how="any")
    signals = pd.DataFrame({s: signal_ma(prices[s], fast, slow)
                            for s in symbols})
    weight = signals.div(signals.sum(axis=1), axis=0).fillna(0)
    returns = prices.pct_change().fillna(0)
    port_ret = (weight.shift(1) * returns).sum(axis=1).fillna(0)
    return port_ret, weight

# 跑一次
ret, w = run_portfolio(["SPY", "TLT", "GLD"], "2010-01-01")
eq = (1 + ret).cumprod()
print("Sharpe:", ret.mean() / ret.std() * (252 ** 0.5))
```

*15 行*代码，从单标的升级到多标的。这*就是* `quant_starter.py` 的精神：*少即是多*。

== 多标的策略的几个常见错误

=== 资金分配不考虑相关性

5 只都是科技股 ETF，等权还是风险集中。*至少* 一只债券 / 商品。

=== 切换标的时"作弊"

回测时换标的需要重新 `dropna`、`shift(1)`。漏掉一个 *轻微* 的对齐错误就能让 Sharpe 涨 0.5。

=== 用"今天" 的信号建"今天" 的仓位

`weight.shift(1)` 是 *必须* 的。漏掉就是 lookahead。

=== 不算成本

多标的的 *换手率* 通常比单标的高。成本要 *按换手率* 算，而不是按交易次数粗估。

== 小结

多标的回测*没*有想象中那么难——大部分代码是从单标的扩展出来的。关键点：*等权* 或 *风险平价*、*日度或月度再平衡*、*资产相关性* 选标的。下一步：把所有多标的的回测结果做 *整合*——*滚动前推* 测试会用到这些组合。

== 动手做

+ 跑一次"SPY+TLT+GLD"的等权组合，对比纯 SPY 双均线的指标。*你* 应该能看到 *Sharpe 提升、Max DD 缩小*。
+ 把 *等权* 改成 *risk parity*，再跑一次。*对比* 两种权重方式下的回撤。
+ 画一张 5 只 ETF 的相关性热力图，*圈出* 相关性 < 0.3 的对——它们是好的 *分散* 配对。
