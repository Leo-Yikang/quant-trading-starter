#import "../template.typ": *

// 第 11 章：参数敏感性

= 参数敏感性

`fast=20, slow=60` 是 *默认值*，不是"最优值"。这章我们系统地扫一遍参数空间，看 *指标* 怎么随参数变化，并引出"过拟合"这个所有量化人绕不开的话题。

== 为什么要扫

*你写的策略有 N 个参数*，你*只*跑了 1 组参数。然后你说"我的策略年化 15%"。这是 *一种*结果，但你不知道这 15% 是*偶然*还是*系统*。如果换个参数，年化立刻跌到 -5%，说明这 15% 不可信。

参数扫描 = 把 *所有合理参数组合* 跑一遍，看 *指标分布*。

== 写一个扫描器

把 `run_backtest` 包一层，做网格扫描：

```python
import itertools
import pandas as pd
import quant_starter as qs

def grid_scan(symbol, fasts, slows, cost_bps=5.0):
    df = qs.load_real_data(symbol, "2010-01-01", None)
    rows = []
    for f, s in itertools.product(fasts, slows):
        if f >= s:
            continue
        bt = qs.run_backtest(df, f, s, cost_bps, symbol)
        m  = qs._calc_metrics(bt.strategy_return, bt.strategy_equity)
        rows.append({
            "fast": f, "slow": s,
            "ann_ret": m["Annual Return"],
            "sharpe":  m["Sharpe"],
            "max_dd":  m["Max DD"],
            "trades":  bt.n_trades,
        })
    return pd.DataFrame(rows)
```

调用：

```python
df = grid_scan("SPY",
               fasts=[5, 10, 15, 20, 30, 50],
               slows=[20, 30, 50, 60, 100, 200],
               cost_bps=5)
print(df.pivot(index="fast", columns="slow", values="sharpe").round(2))
```

输出是一张 *6 × 6* 的 Sharpe 表，行是 fast，列是 slow。

#tip[
  *jupyter* 是这种探索的最佳工具。把上面代码贴到一个 cell 里跑，*反复*改参数范围。比起 CLI，这种交互式的研究效率高 5 倍。
]

== 画一张热力图

```python
import matplotlib.pyplot as plt
import numpy as np

pivot = df.pivot(index="fast", columns="slow", values="sharpe")
fig, ax = plt.subplots(figsize=(8, 6))
im = ax.imshow(pivot.values, cmap="RdYlGn", aspect="auto",
               vmin=-1, vmax=2)
ax.set_xticks(range(len(pivot.columns)))
ax.set_xticklabels(pivot.columns)
ax.set_yticks(range(len(pivot.index)))
ax.set_yticklabels(pivot.index)
ax.set_xlabel("slow")
ax.set_ylabel("fast")
ax.set_title("Sharpe heatmap — SPY 2010-2024")
for i in range(len(pivot.index)):
    for j in range(len(pivot.columns)):
        v = pivot.values[i, j]
        ax.text(j, i, f"{v:.2f}", ha="center", va="center",
                color="black" if abs(v) < 1 else "white", fontsize=8)
plt.colorbar(im, ax=ax)
plt.tight_layout()
plt.savefig("output/param_heatmap.png", dpi=150)
```

*你想看到*：一大片 *绿色*（高 Sharpe）。如果只有 *零星* 几格是绿的，*过拟合* 信号。

== 一个反直觉的发现

跑 SPY 2010-2024 的参数扫描，*几乎任何* fast/slow 组合的 Sharpe 都在 0.3-0.7 之间。*没有*"圣杯参数"。原因是：

+ 在 *长期向上的资产* 上，"持仓时间"是 *主要* 收益来源。
+ *长期* 均线的策略（如 50/200）交易次数少，成本低。
+ *短期* 均线的策略（如 5/15）反应快，但震荡市反复打脸。

*真正的研究*：把 *时间区间* 切成 *多段*（如 2010-2014、2014-2018、2018-2022、2022-2024），看 Sharpe 是不是 *跨段* 一致。

== 什么叫"过拟合"——一个直观的例子

假设你扫了 6×6 = 36 组参数。*必然* 有一组 Sharpe 最高（比如 1.2），但*剩下* 35 组平均只有 0.5。

+ 如果 1.2 是*真*信号，你应该看到 1.2 周围*一大片* 0.8-1.2。
+ 如果 1.2 是*过拟合*噪声，你应该看到它*孤零零* 突出来，旁边都是 0.4-0.6。

*第一种情况*：策略在参数空间*稳健*，不同的快慢均线都"碰巧"捕捉到了趋势特征。
*第二种情况*：策略"恰好"和 SPY 在 2010-2024 这段历史"撞上"了一个巧合——比如 2020 年 3 月的快速金叉刚好配上一个超长慢均线，但*未来*不会再现。

#warn[
  *永远不要* 报"参数扫描的最高 Sharpe"——那*一定*过拟合。要报的是"扫描的 Sharpe 中位数 ± 标准差"。这才是策略 *稳定* 的指标。
]

== 一个更稳的指标：参数稳健性

对每个 fast/slow 组合，可以计算它和 *默认参数* 的指标差异。如果 *差异大*，说明策略对参数*敏感*——这是脆弱的信号。

```python
default_sharpe = df[(df.fast == 20) & (df.slow == 60)]["sharpe"].iloc[0]
df["sharpe_diff_to_default"] = (df["sharpe"] - default_sharpe).abs()
print(df["sharpe_diff_to_default"].describe())
```

*理想*：中位数接近 0，最大值 < 0.3。

== 嵌套交叉验证

*最稳*的做法是把时间分成 *训练集* 和 *测试集*：

```text
|--- 训练 (2010-2018) ---|--- 测试 (2018-2020) ---|
                                     |--- 训练 (2018-2020) ---|--- 测试 (2020-2022) ---|
                                                          ...
```

*训练集*上找最优参数，*测试集*上评估。这是*真正*的"样本外"验证，第 14 章 *滚动前推* 会系统讲。

== 等价参数：fast=20 和 fast=22 差不多

如果 *fast=20* 和 *fast=22* 给出几乎一样的指标，*说明*：

+ 策略在 fast 维度上*不敏感*。
+ 你*可以* 选 22（更平滑）作为默认值，*不必*纠结 20 是不是"恰好"。

反之，如果 fast=20 Sharpe=1.2、fast=22 Sharpe=0.3，这是*不稳定*信号——*没有* 选 20 的合理理由。

#tip[
  *对参数取整*：研究报告里写 "fast = 20" 而不是 "fast = 17"。后者看起来"精调过"，但更可能是*过拟合*。整数化是一种*工程上的纪律*。
]

== 扫参数的两个常见错误

=== 用整个数据集扫 + 选最优 + 在*同一个数据集*报告指标

这*就是* 过拟合。*永远* 至少留 30% 数据不参与扫描。

=== 一次性扫 1000+ 参数

参数组合越多，*撞上*虚假最优的概率越大。控制网格密度：6×6 已经能讲清楚问题，36×36 大概率是在*找噪声*。

== 小结

参数扫描是"判断策略是否过拟合"的最简单工具。*稳健* 的策略在参数空间是大片绿、局部最优和默认参数差距小。*脆弱* 的策略是孤点高、周围一片红。下一章我们讲怎么*画* —— 一张漂亮的图胜过十张数字表。

== 动手做

+ 用上面的 `grid_scan` 函数跑 SPY，把 Sharpe 热力图存到 `output/param_heatmap.png`。
+ *切分时间*：2010-01-01 到 2018-12-31 是"训练"，2019-01-01 到 2024 是"测试"。在训练集上找最优参数，*再用同样的参数* 在测试集上跑。*看看测试 Sharpe 和训练 Sharpe 差多少*。这就是*样本外验证*的雏形。
+ 试试把 *fast* 和 *slow* 都改一格——*20/60 → 19/61*，指标变化大吗？这是*局部敏感性*。
