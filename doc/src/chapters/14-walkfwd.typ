#import "../template.typ": *

// 第 14 章：走出样本内——滚动前推

= 走出样本内：滚动前推

第 11 章我们扫了参数空间，看到"训练集最优"和"测试集最优"通常不一样。这章把这个观察*系统化*——*滚动前推*（Walk-Forward Analysis）是判断策略*是否真的*能在未来工作的最严苛方法。

== 什么是滚动前推

*传统* 的回测：在一个*整段*数据上找最优参数，然后*用同样的数据报告指标*。这是*自我陶醉*。

*滚动前推*：

+ 把数据切成 *多个窗口*。
+ 每个窗口 *前段* 是 *训练*，找最优参数。
+ *后段* 是 *测试*，用前段找到的参数评估。
+ 拼接所有测试段，得到 *样本外* 的连续曲线。

*形式化*：

```
|--- train (5y) ---|--- test (1y) ---|
                    |--- train (5y) ---|--- test (1y) ---|
                                         ...
```

每次都用 *过去 5 年* 找参数，在 *未来 1 年* 测试。*所有测试段* 拼起来就是 *真正的*样本外表现。

#warn[
  *永远不要* 报告"全段训练集上的最优参数 + 训练集指标"——那是 *过拟合* 的代名词。研究报告里写"训练 Sharpe 1.2" *毫无意义*；只有"样本外 Sharpe 0.6" 才有意义。
]

== 一个简单的实现

```python
import pandas as pd
import quant_starter as qs

def walk_forward(df, fasts, slows, cost_bps=5.0,
                 train_years=5, test_years=1):
    """Walk-forward: 在训练段扫参数，在测试段评估。"""
    start = df.index[0]
    end   = df.index[-1]
    out   = []
    pos   = start
    while pos + pd.DateOffset(years=train_years + test_years) <= end:
        train_start = pos
        train_end   = pos + pd.DateOffset(years=train_years)
        test_start  = train_end
        test_end    = train_end + pd.DateOffset(years=test_years)

        train = df[train_start:train_end]
        test  = df[test_start:test_end]

        # 在训练段找最优
        best_sharpe, best_params = -1e9, None
        for f, s in [(f, s) for f in fasts for s in slows if f < s]:
            bt = qs.run_backtest(train, f, s, cost_bps, "TRAIN")
            sh = bt.strategy_return.mean() / bt.strategy_return.std() * (252 ** 0.5)
            if sh > best_sharpe:
                best_sharpe, best_params = sh, (f, s)

        # 在测试段评估
        f, s = best_params
        bt = qs.run_backtest(test, f, s, cost_bps, "TEST")
        out.append({
            "train_start": train_start.date(),
            "test_start":  test_start.date(),
            "test_end":    test_end.date(),
            "fast": f, "slow": s,
            "train_sharpe": best_sharpe,
            "test_sharpe":  bt.strategy_return.mean() / bt.strategy_return.std() * (252 ** 0.5),
            "test_ann_ret": (bt.strategy_equity.iloc[-1] ** (252 / len(bt.strategy_equity)) - 1),
            "test_max_dd":  (bt.strategy_equity / bt.strategy_equity.cummax() - 1).min(),
        })
        pos = test_start
    return pd.DataFrame(out)
```

调用：

```python
df = qs.load_real_data("SPY", "2010-01-01", None)
wf = walk_forward(df,
                  fasts=[10, 15, 20, 30, 50],
                  slows=[30, 50, 60, 100, 200],
                  train_years=4, test_years=1)
print(wf)
```

*输出*：每行是一次"训练→测试"周期。`fast/slow` 是 *训练时* 选出的，`test_sharpe` 是 *真正* 的样本外表现。

== 拼接样本外曲线

上面 `out` 列表里每个元素是一次测试段的回测结果，但 `run_backtest` 返回的是 *完整* `Backtest` 对象（带净值、信号）。把它们的 *测试段* 拼起来：

```python
def stitch_oos(df, fasts, slows, train_years=4, test_years=1):
    start = df.index[0]
    end   = df.index[-1]
    pos   = start
    pieces = []
    while pos + pd.DateOffset(years=train_years + test_years) <= end:
        train_end = pos + pd.DateOffset(years=train_years)
        test_end  = train_end + pd.DateOffset(years=test_years)
        train = df[pos:train_end]
        test  = df[train_end:test_end]
        if len(test) < 50:
            break
        # ... find best, run on test ...
        best_sharpe, best = -1e9, None
        for f, s in [(f, s) for f in fasts for s in slows if f < s]:
            bt = qs.run_backtest(train, f, s, 5.0, "T")
            sh = bt.strategy_return.mean() / bt.strategy_return.std() * (252 ** 0.5)
            if sh > best_sharpe:
                best_sharpe, best = sh, (f, s)
        bt_test = qs.run_backtest(test, *best, 5.0, "T")
        pieces.append(bt_test.strategy_return)
        pos = train_end
    return pd.concat(pieces)
```

*结果*：一个 *完整* 的、*跨多个周期* 的样本外日收益序列。*这* 才是策略的"真实"表现。

== 怎么解读样本外结果

跑完上面 `walk_forward` 后，看 *test_sharpe* 的统计：

#table(
  columns: (auto, 1fr),
  align: (left, left),
  stroke: 0.4pt + gray,
  table.header([*统计量*], [*解读*]),
  [test_sharpe 的中位数], [期望的"未来 Sharpe"],
  [test_sharpe 的均值],   [受极端值影响，看均值不如看中位数],
  [test_sharpe < 0 的比例], [失败窗口的比例],
  [test_sharpe 的标准差],   [Sharpe 的稳定性],
  [test_ann_ret 的中位数], [期望的"未来年化"],
  [test_max_dd 的最小值],  [最坏的"未来回撤"],
)

#warn[
  *中位数* 永远比 *均值* 重要。一个策略 10 个测试窗口里 9 个亏、1 个赚 10 倍，*均值* 看起来不错，*中位数* 是亏的。报告均值*误导*自己。
]

== 一个真实的数字示例（示意）

SPY 2010-2024，训练 4 年 + 测试 1 年，fast ∈ [10,50]、slow ∈ [30,200]：

#table(
  columns: (auto, auto, auto, auto, auto),
  align: (left, right, right, right, right),
  stroke: 0.4pt + gray,
  table.header(
    [*训练段*], [*测试段*], [*fast/slow*], [*train_sharpe*], [*test_sharpe*],
  ),
  [2010-14], [2014-15], [10/30],  [0.85], [0.32],
  [2011-15], [2015-16], [15/60],  [0.92], [0.41],
  [2012-16], [2016-17], [20/100], [0.88], [0.65],
  [2013-17], [2017-18], [20/60],  [0.91], [0.55],
  [2014-18], [2018-19], [20/60],  [0.79], [0.12],
  [2015-19], [2019-20], [15/50],  [0.95], [0.45],
  [2016-20], [2020-21], [10/30],  [1.20], [-0.30],
  [2017-21], [2021-22], [20/100], [0.85], [0.20],
  [2018-22], [2022-23], [50/200], [0.80], [0.50],
  [2019-23], [2023-24], [50/200], [0.82], [0.60],
)

*观察*：

+ `train_sharpe` 普遍 0.8-1.2，看起来*很有希望*。
+ `test_sharpe` 普遍 0.2-0.6，*折半*。
+ 2020 测试窗口（COVID 大波动）test_sharpe = -0.3——*单一窗口不能说明策略失效*，但 *样本外均值下降* 是真实的。
+ `fast/slow` 在 50/200 后趋于稳定，*信号* 切换到 *慢趋势*。

*结论*：在样本外，*期望 Sharpe 约 0.4*，远低于训练集 0.9。这是*典型* 的样本外折损——任何策略都会发生，但*过拟合多*的策略折损更大。

#note[
  一个经验法则：*样本外 Sharpe 大约是样本内的 50-70%*。如果你训练 Sharpe 1.0、样本外只有 0.2，*可能*过拟合严重。如果样本外还有 0.6-0.7，策略 *相对稳健*。
]

== 锚定 (Anchored) vs 滚动 (Rolling)

* 滚动：每次训练段长度固定（5 年）。
* 锚定：训练段*越来越长*——第一次用 5 年，第二次用 6 年，第三次用 7 年……

*锚定* 的优势：用*全部*历史数据训练，更*稳*。劣势：早期样本少、*不可比*。

*对中低频策略*，*滚动* 更常见。

== 复杂度控制：参数空间 vs 训练样本

*训练 4 年* ≈ 1000 个交易日。如果参数空间 5×5 = 25，*每个组合 1000/25 = 40* 个交易日——*过少*。建议：

+ 训练至少 3-5 年。
+ 参数空间 5-20 个组合，*不要*超过 30。
+ *最少* 30-50 个交易日 / 参数组合*才有意义*。

#tip[
  参数 *连续* 时（如 fast 从 5 到 100），用 *步长* 控制：fast = 5, 15, 25, 35, 45——5 档。连续扫（如 fast = 5, 6, 7, ..., 50）= 46 档，*几乎一定过拟合*。
]

== 多次"重抽样"：CPA / Monte Carlo

*进阶* 技巧：对样本外收益做 *重抽样*（bootstrap），得到 Sharpe 的 *置信区间*。

```python
def bootstrap_sharpe(ret, n_iter=1000, block_size=60):
    """块自助法：用连续 block 抽样估计 Sharpe 分布。"""
    sharpes = []
    n = len(ret)
    for _ in range(n_iter):
        # 抽 block
        blocks = [ret.iloc[i:i+block_size]
                  for i in range(0, n, block_size)]
        sample = pd.concat(np.random.choice(blocks, len(blocks)))
        sh = sample.mean() / sample.std() * (252 ** 0.5)
        sharpes.append(sh)
    return np.percentile(sharpes, [5, 50, 95])
```

*解读*：5% 分位、50% 分位、95% 分位。*真正的* Sharpe *有 90% 概率* 落在 [5%, 95%] 区间。

#note[
  *块自助法* 解决 *日收益不独立* 的问题——金融时间序列有 *波动率聚集*（大波动后跟大波动），*独立抽样* 会低估不确定性。`block_size=60` ≈ 一个季度，是常见选择。
]

== 小结

滚动前推是 *判断策略真实表现* 的标准工具。它不保证*未来*赚钱，但它*极大地降低*你*被过拟合骗*的概率。任何"严肃"策略研究都应该 *至少* 跑一次 walk-forward——尤其是当你要*真实*上钱时。

== 动手做

+ 把 `walk_forward` 函数实现完整，*至少 5 个训练-测试窗口*，拼成 *样本外曲线*。
+ 计算样本外 Sharpe 的中位数、最小值。*对比* 第 11 章的全段扫描结果，*看看折损有多大*。
+ *改变* 训练 / 测试长度（如 2y/6m、6y/2y），看样本外结果 *稳定吗*。如果 5y/1y 和 2y/6m 给出*完全不同*的 Sharpe，*说明样本还不够*。
