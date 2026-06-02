#import "../template.typ": *

// 第 12 章：画一张漂亮的回测图

= 画一张漂亮的回测图

`output/equity_curve.png` 是个*不错的起点*——三面板图、价格+均线+净值+回撤都齐了。但研究阶段你需要更多：*滚动指标*、*多策略对比*、*月度热力图*。这章教你*扩展*默认的画图函数。

== 默认图的解构

源码 258-302 行用 matplotlib 画了三面板：

```python
fig, (ax_price, ax_eq, ax_dd) = plt.subplots(
    3, 1, figsize=(12, 9), sharex=True,
    gridspec_kw={"height_ratios": [3, 2, 1.2]})
```

*关键设计*：

+ `sharex=True`：三张子图共享 X 轴，*缩放一张* 三张同步——比单独三张图体验好很多。
+ `height_ratios=[3, 2, 1.2]`：价格面板最高，净值次之，回撤最矮。符合"价格是主信息、净值是结果、回撤是风险"的层级。
+ `figsize=(12, 9)`：宽 12 英寸、高 9 英寸，配 `dpi=150`，输出约 1800×1350 像素——既适合屏幕也适合打印。

#note[
  `sharex=True` 在你画"年/月/日"时间序列时几乎是默认选择。*没有*它，三张子图的时间范围会*各自*调整，缩放时出现"上图是 2020，下图是 2019"的诡异情况。
]

== 五个改进方向

默认图*完整*，但*研究*阶段你会想加：

+ *交易标记*：在金叉/死叉位置画一个 *向上/向下三角*。
+ *滚动 Sharpe*：图上叠一条 252 日滚动 Sharpe 曲线，*直观* 看"策略在哪些时期最稳"。
+ *基准对比*：在净值面板上画基准，但*归一化* 到 *起点相同*，方便看 *超/输* 多少。
+ *回撤起点*：在回撤面板上*标注*每个回撤周期的"山顶"和"谷底"。
+ *月度收益热力图*：独立的一张大图，展示策略在每一年每个月的收益。

下面逐个实现。

== 1. 交易标记

`quant_starter.py` 的 `signal` 是 0/1 时序，*变化* 的那天就是交易：

```python
trades_up   = (bt.position.diff() ==  1)   # 建仓
trades_down = (bt.position.diff() == -1)   # 平仓

ax_price.scatter(bt.price.index[trades_up],   bt.price[trades_up],
                 marker="^", color="green", s=80, zorder=5, label="Buy")
ax_price.scatter(bt.price.index[trades_down], bt.price[trades_down],
                 marker="v", color="red",   s=80, zorder=5, label="Sell")
```

*小细节*：`zorder=5` 把标记放到最上层，不被价格线遮住。`s=80` 是 marker 大小，适中。

== 2. 滚动 Sharpe

```python
rolling_sharpe = (
    bt.strategy_return
      .rolling(252)
      .mean() / bt.strategy_return.rolling(252).std()
      * (252 ** 0.5)
)
ax_eq2 = ax_eq.twinx()  # 双 Y 轴
ax_eq2.plot(rolling_sharpe.index, rolling_sharpe.values,
            color="orange", linewidth=0.8, alpha=0.6, label="Rolling Sharpe")
ax_eq2.axhline(0, color="gray", linewidth=0.5, linestyle="--")
ax_eq2.set_ylabel("Rolling Sharpe (252d)", color="orange")
ax_eq2.tick_params(axis="y", labelcolor="orange")
```

`twinx()` 创建共享 X 轴但独立 Y 轴的"副图"。左轴是净值，右轴是 Sharpe。

#warn[
  滚动 Sharpe 在前期（< 252 天）是 NaN——pandas 的 `rolling` 默认需要完整窗口。可以用 `min_periods=60` 让它在 60 天后就*开始*有值，但早期数字意义不大。
]

== 3. 基准"超/输"曲线

*资金相对曲线*（Relative Equity）显示策略*比基准多赚/少赚多少*：

```python
relative = bt.strategy_equity / bt.buy_hold_equity
ax_eq.plot(relative.index, relative.values,
           color="purple", linewidth=1.2, label="Relative")
ax_eq.axhline(1.0, color="gray", linewidth=0.5, linestyle="--")
```

*解读*：曲线*持续上升*意味着策略在*持续跑赢*基准。曲线*下行*则相反。*横盘*说明两者表现相当。

== 4. 回撤周期标注

```python
# 找到每个回撤周期的"终点"（即 dd 最深的点）
in_dd = bt.drawdown < 0
ends   = bt.drawdown[in_dd].index
if len(ends) > 0:
    worst = ends[0]   # 简化：第一个回撤周期的终点
    worst_val = bt.drawdown.loc[worst]
    ax_dd.annotate(f"{worst_val:.1%}",
                   xy=(worst, worst_val),
                   xytext=(0, -20), textcoords="offset points",
                   ha="center", color="darkred", fontsize=9)
```

*更完整*的做法是识别所有"局部回撤周期"——用 scipy 的 `find_peaks`：

```python
from scipy.signal import find_peaks
peaks, _ = find_peaks(bt.strategy_equity.values)   # 净值高点
troughs, _ = find_peaks(-bt.strategy_equity.values) # 净值低点
```

每个 peak 到下一个 trough 就是一次回撤。

== 5. 月度收益热力图

这是一个 *独立大图*，用 *seaborn* 画：

```python
import seaborn as sns
import numpy as np

monthly = (1 + bt.strategy_return).resample("M").prod() - 1
heat = monthly.to_frame("ret")
heat["year"]  = heat.index.year
heat["month"] = heat.index.month
pivot = heat.pivot(index="year", columns="month", values="ret")

fig, ax = plt.subplots(figsize=(10, 6))
sns.heatmap(pivot, annot=True, fmt=".1%", center=0,
            cmap="RdYlGn", cbar_kws={"label": "Monthly return"}, ax=ax)
ax.set_title(f"{bt.symbol}  —  Monthly return heatmap")
ax.set_ylabel(""); ax.set_xlabel("Month")
plt.tight_layout()
plt.savefig("output/monthly_heatmap.png", dpi=150)
```

*解读*：*绿色*月份 = 赚，*红色*月份 = 亏。*整片红*的年份（如 2022）一目了然。*整片绿*的年份（如 2019）也清楚。

#note[
  月度收益是 *复利*：`prod() - 1` 把月度日收益连乘。比 *加和* (`sum()`) 更准——加和近似于 *日收益 × 22*，对低收益不敏感；复利对大波动月份敏感。
]

== 颜色和字体

matplotlib 默认风格已经不错，但研究阶段你可能想"看起来更专业"：

```python
plt.rcParams.update({
    "font.family": "serif",
    "font.size": 10,
    "axes.spines.top": False,
    "axes.spines.right": False,
    "axes.grid": True,
    "grid.alpha": 0.3,
})
```

*细节*：

+ `spines.top = False` 去掉上边框、看起来更干净。
+ `grid.alpha = 0.3` 让网格线*不抢戏*。
+ 字体 `serif` 在 PDF 输出时清晰——*研究论文级*。

== 颜色搭配

- 策略：蓝 (`#2563eb`)
- 基准：灰 (`#64748b`)，虚线
- 回撤：红 (`#dc2626`)，淡填充
- 买入标记：绿三角
- 卖出标记：红三角

*避免*：红+绿同时高饱和（色盲不友好）；黑底亮色（打印惨不忍睹）。

#tip[
  学术 / 投行风格的颜色搭配：navy + grey + crimson。看上去*严肃*，避免饱和度过高的原色。
]

== 导出：什么格式

+ *PNG*：默认，屏幕友好。
+ *SVG / PDF*：矢量图，论文和演示文稿用。在 matplotlib 里改 `plt.savefig("fig.svg")` 即可。
+ *交互式 HTML*：用 `plotly` 重画，可以在 Jupyter 里放大缩小——研究阶段非常方便。

```python
import plotly.graph_objects as go
fig = go.Figure()
fig.add_trace(go.Scatter(x=bt.strategy_equity.index,
                         y=bt.strategy_equity.values,
                         name="Strategy"))
fig.add_trace(go.Scatter(x=bt.buy_hold_equity.index,
                         y=bt.buy_hold_equity.values,
                         name="Buy & Hold",
                         line=dict(dash="dash")))
fig.write_html("output/equity.html")
```

#note[
  *经验*：研究阶段用 `plotly` 看交互，发表阶段用 matplotlib 出 PDF。*两套* 都学会。
]

== 小结

一张合格的回测图至少包含：价格+信号+持仓期（顶）、净值+基准（中）、回撤（底）。研究阶段加交易标记、滚动 Sharpe、相对曲线、月度热力图。这些扩展是*几乎*每个开源回测框架（`backtrader`、`zipline`）的标配。

== 动手做

+ 把 `trades_up` 和 `trades_down` 的散点图加到默认 `equity_curve.png` 上。
+ 写一个函数 `bt.plot_rolling_sharpe(bt, window=252)`，把滚动 Sharpe 画在第二面板的 *twinx* 上。
+ 用 `seaborn.heatmap` 画一张 SPY 在 `MA(20/60)` 策略下的月度收益热力图。*你能从图上读出哪些"灾难年"吗*？
