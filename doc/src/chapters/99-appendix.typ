#import "../template.typ": *

// 附录

= 附录

== 附录 A：指标速查表

#table(
  columns: (auto, auto, 1fr, 1fr),
  align: (left, left, left, left),
  stroke: 0.4pt + gray,
  table.header(
    [*指标*], [*代码*], [*公式*], [*解读阈值*],
  ),
  [Total Return],   [`eq.iloc[-1] - 1`],      [终值减 1],                       [越大越好，但要看时间],
  [Annual Return],  [`eq ** (252/n) - 1`],     [复利年化],                       [> 0，> 8% 已属不错],
  [Annual Vol],     [`std * sqrt(252)`],       [日波动年化],                     [股票 15-25%],
  [Sharpe],         [`mean / std * sqrt(252)`], [(μ - rf) / σ],                   [> 0.5 合格，> 1 好],
  [Max DD],         [`(eq / cummax - 1).min()`], [最大回撤],                      [>-30% 难拿住],
  [Calmar],         [`ann_ret / |max_dd|`],    [年化 / 最大回撤],                [> 0.5 合格],
  [Win %],          [`(ret > 0).mean()`],       [日收益为正比例],                 [趋势策略 30-50%],
  [Trades],         [`position.diff().abs().sum()`], [换手次数],                   [越低越省成本],
  [Exposure],       [`position.mean()`],         [在市场里时间占比],               [高 = 像持有],
)

== 附录 B：参数与默认

#table(
  columns: (auto, auto, 1fr),
  align: (left, left, left),
  stroke: 0.4pt + gray,
  table.header([*参数*], [*默认*], [*含义*]),
  [`--symbol`],    [`SPY`],      [Yahoo Finance 代码],
  [`--start`],     [`2018-01-01`], [起始日期],
  [`--end`],       [今天],       [结束日期（不传为今天）],
  [`--fast`],      [20],         [短期均线窗口],
  [`--slow`],      [60],         [长期均线窗口],
  [`--cost-bps`],  [0.0],        [往返交易成本（基点）],
  [`--demo`],      [off],        [用合成数据而非真实数据],
)

== 附录 C：常见命令清单

```bash
# 装环境
uv sync

# 跑 demo
uv run quant_starter.py --demo

# 跑真实数据（默认 SPY）
uv run quant_starter.py

# 跑 QQQ
uv run quant_starter.py --symbol QQQ --start 2010-01-01

# 跑沪深 300
uv run quant_starter.py --symbol 510300.SS --start 2015-01-01

# 改参数
uv run quant_starter.py --fast 10 --slow 30

# 加成本
uv run quant_starter.py --cost-bps 5

# 成本压力测试
for c in 0 2 5 10 20 50; do
  uv run quant_starter.py --symbol SPY --cost-bps $c | grep "Annual"
done

# 装 Jupyter
uv add --dev jupyter
uv run jupyter lab

# 跑这本书
cd doc
typst compile book.typ book.pdf
```

== 附录 D：术语表

#table(
  columns: (auto, 1fr),
  align: (left, left),
  stroke: 0.4pt + gray,
  table.header([*术语*], [*解释*]),
  [bps],   [basis point，1 bp = 0.01%],
  [OHLCV], [Open/High/Low/Close/Volume，K 线五要素],
  [CAGR],  [Compound Annual Growth Rate，复利年化收益],
  [Sharpe], [单位波动率换多少收益，> 0.5 合格],
  [Sortino], [类似 Sharpe，但分母是下行波动],
  [Calmar], [年化收益 / |最大回撤|],
  [Max DD], [最大回撤，从历史最高到当前最低],
  [VaR],   [Value at Risk，在险价值],
  [CVaR],  [Conditional VaR，超出 VaR 部分的期望],
  [ADF],   [Augmented Dickey-Fuller，单位根检验],
  [ARIMA], [自回归滑动平均模型],
  [GARCH], [波动率聚类模型],
  [KDJ],   [随机指标],
  [RSI],   [相对强弱指标],
  [ATR],   [平均真实波幅，常用于止损],
  [EMA],   [指数移动平均],
  [HMM],   [隐马尔可夫模型，常用于状态识别],
  [PnL],   [Profit and Loss，盈亏],
  [AUM],   [Assets Under Management，管理规模],
  [Slippage], [实际成交价与信号价之差],
  [Drawdown], [回撤],
  [Rebalance], [再平衡],
  [Walk-Forward], [滚动前推],
  [Out-of-Sample], [样本外],
  [In-Sample],    [样本内],
  [Overfitting],  [过拟合],
  [Survivorship Bias], [生存者偏差],
  [Lookahead Bias],    [未来信息泄露],
)

== 附录 E：常见错误速查

+ *缺 `shift(1)`*：策略偷看未来。→ 检查所有 `position` 计算。
+ *成本是 0*：回测虚高。→ 加 `--cost-bps 5` 起步。
+ *数据 < 252 天*：年化指标不稳定。→ 用 ≥ 3 年数据。
+ *指标是 NaN*：均线窗口超过数据长度。→ 改 `--fast/--slow`。
+ *没有 cummax*：回撤算错。→ 用全局 `cummax()`。
+ *Sharpe 异常高*：标准差接近 0（市场没有波动）。→ 检查 `daily_std`。
+ *Pyproject 写错版本*：pandas 旧版不兼容。→ `uv sync` 重新对齐。

== 附录 F：延伸阅读

*入门*：

+ Yves Hilpisch, *Python for Finance* —— O'Reilly，2018 第二版。
+ Stefan Jansen, *Machine Learning for Algorithmic Trading* —— 2020。

*经典*：

+ John Murphy, *Technical Analysis of the Financial Markets* —— 均线理论的"原始"教材。
+ Robert Pardo, *Design, Testing, and Optimization of Trading Systems* —— 滚动前推的奠基人之一。

*学术*：

+ Andrew Lo, *Adaptive Markets* —— 金融市场的"自适应"视角。
+ Marcos López de Prado, *Advances in Financial Machine Learning* —— 微观结构、特征工程、样本外评估。
+ Ernest Chan, *Quantitative Trading* —— 实战派入门。

*开源项目*（推荐 clone 一个读源码）：

+ *Zipline-reloaded*（https://github.com/stefan-jansen/zipline-reloaded）
+ *Backtrader*（https://github.com/mementum/backtrader）
+ *VectorBT*（https://github.com/polakowo/vectorbt）

== 附录 G：本书源代码清单

```text
quant-trading-starter/
├── .python-version
├── pyproject.toml
├── requirements.txt
├── quant_starter.py           # 主脚本，355 行
├── output/                    # 运行结果
└── doc/                       # 本书
    ├── README.md              # 编译说明
    ├── book.typ               # 主入口
    └── src/
        ├── template.typ       # 共享模板
        ├── utils.typ          # 工具
        └── chapters/
            ├── 00-preface.typ
            ├── 01-intro.typ
            ├── 02-env.typ
            ├── 03-data.typ
            ├── 04-pandas.typ
            ├── 05-ma-strategy.typ
            ├── 06-walkthrough.typ
            ├── 07-first-run.typ
            ├── 08-metrics.typ
            ├── 09-pitfalls.typ
            ├── 10-costs.typ
            ├── 11-params.typ
            ├── 12-plot.typ
            ├── 13-multisymbol.typ
            ├── 14-walkfwd.typ
            ├── 15-risk.typ
            ├── 16-next.typ
            └── 99-appendix.typ
```

== 致谢

写这本书时反复参考：

+ *pandas* 官方文档（https://pandas.pydata.org）
+ *yfinance* 文档（https://pypi.org/project/yfinance/）
+ *matplotlib* 官方教程
+ *uv* 文档（https://docs.astral.sh/uv/）

特别感谢开源量化社区（QuantConnect、Zipline、Backtrader 的作者们）——他们让"个人也能做严肃量化研究"成为可能。

#v(2em)

#align(center)[
  本书使用 Typst 排版，源代码随项目一起发布。\
  如果你发现错别字、技术错误、或*有* 改进建议，欢迎提 issue / PR。
]
