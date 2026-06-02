#import "../template.typ": *

// 第 4 章：用 pandas 处理时间序列

= 用 pandas 处理时间序列

`pandas` 是 Python 里数据分析的事实标准。量化策略 90% 的时间都花在 DataFrame 上：取数、对齐、算指标、做时序运算。这章只讲回测真正用得上的部分，不求全。

== 两个核心数据结构

`pandas` 有两个你必须分清的结构：

#table(
  columns: (auto, 1fr, 1fr),
  align: (left, left, left),
  stroke: 0.4pt + gray,
  table.header([*类型*], [*类比*], [*回测里的角色*]),
  [`Series`],   [一列，带标签],      [价格序列、信号序列、收益序列],
  [`DataFrame`], [一个表格，每列一个 Series], [整个行情 + 指标的总表],
)

`Series` 有一维的 *index*（行标签）。回测里几乎所有 `Series` 的 index 都是 `DatetimeIndex`——时间戳。`DataFrame` 可以看作共享同一个 index 的若干 `Series` 的字典。

== 算一个移动平均

我们试着在 SPY 数据上算 20 日均线和 60 日均线：

```python
import pandas as pd
import yfinance as yf

df = yf.download("SPY", start="2020-01-01",
                 auto_adjust=True, progress=False)
df.columns = df.columns.get_level_values(0)  # 拍平
close = df["Close"]

ma20 = close.rolling(20).mean()
ma60 = close.rolling(60).mean()

result = pd.DataFrame({"close": close, "MA20": ma20, "MA60": ma60})
print(result.tail())
```

`rolling(20).mean()` 的含义：每个时间点取它前面 20 个数（含自己）的平均。*前面 20 个数* 是关键——它意味着*当天的均线不知道当天的收盘价之后会怎么动*，这是回测正确性的基础。

#note[
  `rolling(20).mean()` 默认 `min_periods=20`，所以前 19 天是 `NaN`。如果你看到某段日期均线缺失，*不要*拿零去填充，会污染指标。
]

== 算日收益率

最常用的收益是"今日相对昨日的变化率"：

```python
ret = close.pct_change()
```

`pct_change()` 的语义是 `(今天 - 昨天) / 昨天`。第 0 天没有"昨天"，所以是 `NaN`。这种"边缘位置为 NaN"是 pandas 的常见约定，后面回测里要小心处理。

#tip[
  `ret.iloc[0]` 永远是 `NaN`。一种偷懒但常用的处理：第 162 行的 `market_return = price.pct_change().fillna(0.0)`——把首日的 NaN 当 0 处理，相当于"第一天不动"。这是工程上的小技巧，不是理论。
]

== 累计收益（资金曲线）

```python
equity = (1 + ret).cumprod()
```

*复利* 的实现：(1 + 每日收益率) 连乘。第一天 1.0，第二天 1.005，第三天 1.005 × 1.003... 这就是"用 1 块钱起家，到某天变成多少钱"。

== 时间对齐

回测里经常要把"信号"和"价格"对齐。比如：今天收盘看到"金叉"，*明天* 开盘才能买——这叫 *延迟一天* 执行。

```python
signal = (ma20 > ma60).astype(int)   # 0 或 1
position = signal.shift(1)            # 整体下移一天
```

`shift(1)` 是 pandas 里最常用的"时序运算"之一。语义：把整列往下挪一天。*第 t 天的 position 等于第 t-1 天的 signal*。

#warn[
  *不 shift 就会偷看未来*。很多新手在 `signal` 生成后直接当作"今天的仓位"去算收益，等于让模型在收盘前看到收盘价——这是回测里最容易犯、最致命、最普遍的错误。永远记得：信号在 *收盘后* 生成，仓位在 *次日开盘* 才生效。
]

== 算最大回撤

回撤 = 当前净值 / 历史最高净值 - 1：

```python
rolling_max = equity.cummax()
drawdown = equity / rolling_max - 1
max_dd = drawdown.min()
```

`cummax()` 是"截至当前的最大值"。它和 `rolling(window).max()` 不一样：前者是 *从开头* 取最大，后者是 *固定窗口*。回撤必须用 *从开头* 的最高点，否则你算的是"窗口内"回撤，不是真实的"我从山顶到谷底"回撤。

== 实战片段：把上面的拼起来

```python
import pandas as pd
import yfinance as yf

def quick_ma(close, fast=20, slow=60):
    ma_f = close.rolling(fast).mean()
    ma_s = close.rolling(slow).mean()
    signal   = (ma_f > ma_s).astype(int)
    position = signal.shift(1).fillna(0).astype(int)
    return ma_f, ma_s, signal, position

df = yf.download("SPY", start="2018-01-01",
                 auto_adjust=True, progress=False)
df.columns = df.columns.get_level_values(0)
close = df["Close"]

ma_f, ma_s, sig, pos = quick_ma(close)
ret   = close.pct_change().fillna(0)
strat = (pos * ret)
equity = (1 + strat).cumprod()

print("Sharpe  :", strat.mean() / strat.std() * (252 ** 0.5))
print("Max DD  :", (equity / equity.cummax() - 1).min())
print("Trades  :", pos.diff().abs().sum())
```

这一段几乎是 `quant_starter.py` 的精简版。你不需要"运行整个项目"也能验证逻辑。

== 索引：loc 和 iloc

`pandas` 的索引器有两种，必须分清：

+ `df.loc["2020-01-01"]`：用 *标签* 选——日期。
+ `df.iloc[0]`：用 *位置* 选——第几行。

```python
close.loc["2024-01-15"]   # 2024-01-15 那天的收盘价
close.iloc[0]              # 第一行
close.iloc[-1]             # 最后一行
```

回测里 99% 时候用 `loc`——因为我们要按日期选。但内部算移动平均等操作 pandas 会自动用向量运算。

#tip[
  `df["Close"]["2020-01-01"]` 在新版本 pandas 里会报警告。规范写法是 `df.loc["2020-01-01", "Close"]` 或 `df["Close"].loc["2020-01-01"]`。
]

== 缺失值与对齐

合并多只股票的价格时，常常遇到"两个 Series 长度不同、日期不对齐"。`pandas` 的 `reindex` + `ffill` 是标准工具：

```python
a = close_a.reindex(close_b.index, method="ffill")
```

`reindex` 让 `a` 改成和 `b` 同样的日期索引。`method="ffill"` 表示"前面的空位用前一个有效值填"——这在日内、跨市场数据上很有用。

== 画一张图

光看数字不直观。`pandas` 集成了 `matplotlib`：

```python
import matplotlib.pyplot as plt

ax = equity.plot(label="Strategy", linewidth=1.5)
(1 + ret.cumsum()).plot(ax=ax, label="Buy & Hold",
                        linestyle="--", color="gray")
ax.legend()
plt.show()
```

第 12 章我们会系统地讲"怎么画一张合格的回测图"。

== 性能：不必过早优化

新手常陷入"用 for 循环算指标"的陷阱，结果跑一个 10 万行的回测要五分钟。`pandas` 的 `.rolling()、.shift()、.pct_change()` 都是 *向量化* 的——一行等价于一段循环，C 写的底层，几十毫秒跑完。

经验法则：能写成 *DataFrame 一行* 就别写循环。如果实在要写循环，再用 `numba` 或 `polars` 加速。先把逻辑跑对，再说快慢。

== 小结

`pandas` 提供了回测需要的所有基础：滚动算子、收益率、时间对齐、累计曲线、回撤。这些操作本质上是 *向量化* 的——一行替代一段循环。`shift(1)` 这个"延迟一天"的小动作是回测正确性的关键，永远别忘了它。

== 动手做

+ 用 `df = yf.download("QQQ", start="2018-01-01", auto_adjust=True, progress=False)` 抓 QQQ 数据，仿照上面的 `quick_ma` 写一遍。
+ 把"延迟一天"那行 `shift(1)` 删掉，看看 Sharpe 怎么变化。*这就是偷看未来的代价*——它会让指标爆表，但实盘完全跑不出来。
+ 试试 `df["Close"].rolling(20).std() * (252**0.5)`，这是年化波动率。先在心里猜猜 SPY 是多少，再算出来对照。
