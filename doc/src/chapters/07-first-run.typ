#import "../template.typ": *

// 第 7 章：跑通你的第一次回测

= 跑通你的第一次回测

代码读完了，*动手跑一次*。这章我们做四件事：跑 demo、跑真实数据、看输出文件、试不同参数。

== 第一次跑：demo 模式

```bash
uv run quant_starter.py --demo
```

你看到的输出会分成三段：

#table(
  columns: (auto, 1fr),
  align: (left, left),
  stroke: 0.4pt + gray,
  table.header([*输出段*], [*来源*]),
  [回测信息头（标的、周期、参数、交易次数）], [`print_report` 头部],
  [指标表（Strategy vs Buy & Hold）],          [`print_report` 表格],
  [保存路径（png、csv 路径）],                  [`save_outputs`],
)

demo 数据是 *确定性* 的：每次跑结果完全一样。这点很重要——意味着你能用 demo 验证 *代码逻辑* 是不是对的，而不用担心市场噪音。

== 看输出文件

脚本在 `output/` 下写了三个文件：

```text
output/
├── equity_curve.png        # 三面板图：价格+均线 / 净值 / 回撤
├── backtest_result.csv     # 每日明细：close、MA、信号、仓位、收益、净值、回撤
└── metrics.csv             # 策略 vs 基准的指标对比
```

逐个看：

=== equity_curve.png

打开看。三张子图共享 X 轴：

+ *上图*：收盘价（黑）、MA fast（蓝）、MA slow（红）、蓝色淡色块表示"持仓期"。
+ *中图*：策略净值（蓝实线） vs 买入持有（灰虚线）。水平虚线 = 1.0（起点）。
+ *下图*：回撤面积图，红色填充，永远 ≤ 0。

先 *整体看*：

- 策略的线是不是在基准之上？
- 回撤最深到哪？出现在什么时候？
- 持仓期（蓝色块）是不是对应了价格上行段？

*如果策略明显跑赢基准，恭喜你看到的是一个"幸运"的 demo*。下面你会看到，这种幸运很难复制到真实数据上。

=== backtest_result.csv

`pandas.DataFrame` 的 `to_csv` 默认输出，行数 = 数据条数。列名：

```
date, close, ma_20, ma_60, signal, position, market_return,
strategy_return, buy_hold_equity, strategy_equity, drawdown
```

最右两列 `strategy_equity` 和 `drawdown` 是 *已经累计的* 净值和回撤，方便你画图。中间 `signal` 和 `position` 这两列尤其值得对照看：除了*第一天*，`position` 永远是 `signal` 的"延后一格"。

=== metrics.csv

只有 7 行 × 2 列：

```text
,Strategy,Buy & Hold
Total Return,0.xxxxx,0.xxxxx
Annual Return,...
Annual Vol,...
Sharpe,...
Max DD,...
Calmar,...
Win %,...
Trades,xx,xx
Exposure,xx%,xx%
```

(注意：上面 *Trades* 和 *Exposure* 只在策略列出现，因为基准没有这两个概念。源码第 226 行 `pd.DataFrame({"Strategy": s, "Buy & Hold": b})` 把它们混入，可能导致 metrics.csv 在某些 pandas 版本上列对齐略错位——这是个小工程瑕疵。)

== 跑真实数据

确认 demo 没问题后，跑 SPY：

```bash
uv run quant_starter.py --symbol SPY --start 2018-01-01
```

注意：默认 `--end` 是今天。Yahoo Finance 会返回 2018-01-02 到今天的所有交易日（约 2000+ 条）。

#warn[
  `yfinance` 偶尔会因为 Yahoo 限流或服务器问题失败，输出 `No data downloaded` 之类。重试一次通常就好。如果持续失败，先回 demo 模式把代码改完，等网络好了再下真实数据。
]

跑其他资产：

```bash
uv run quant_starter.py --symbol QQQ --start 2010-01-01   # 纳斯达克 100
uv run quant_starter.py --symbol 510300.SS --start 2015-01-01  # 沪深 300
```

== 试不同参数

```bash
uv run quant_starter.py --symbol SPY --fast 10 --slow 30
uv run quant_starter.py --symbol SPY --fast 50 --slow 200
uv run quant_starter.py --symbol SPY --fast 20 --slow 60 --cost-bps 5
```

每个组合跑一次，记录指标在纸上（或在 `metrics.csv` 里）。这是 *最朴素* 的参数研究——第 11 章会讲怎么 *系统* 地扫。

#tip[
  *经验*：在 SPY 这种长期向上的资产上，*几乎* 任何参数都比"买入持有"差。原因很简单——大牛市里"持币观望"都在亏。均线策略只有在震荡市才有相对优势。
]

== 翻车常见原因

新手第一次跑常见错误：

+ *Python 版本不够*：`uv run` 会按 `.python-version` 自动选。如果你的 `uv` 太老，需要先升级。
+ *网络问题*：真实数据下载失败时，去 demo 模式继续。
+ *包没装全*：跑 `uv sync` 重新对齐。
+ *matplotlib 找不到字体*：图里中文是方块。装一下 `matplotlib` 里的中文字体（macOS 自带苹方/冬青黑，Windows 自带微软雅黑，Linux 装 `fonts-noto-cjk`）。
+ *目录权限*：在某些环境里 `output/` 写不进去，看错误信息改路径。

== 看指标但不"信"指标

回测输出的是 *历史*，不是 *未来*。你看到的 18% 年化是过去 7 年这条特定规则在 SPY 上跑出来的——它对 2026 年和以后没有任何保证。第 8 章会教你怎么 *批判* 指标；第 9 章会系统讲陷阱；第 14 章会讲怎么 *样本外* 验证。

== 一个完整的"实验记录"模板

建议每次跑都记一张表：

#table(
  columns: (auto, auto, auto, auto, auto, auto, auto, 1fr),
  align: (left, left, left, left, left, left, left, left),
  stroke: 0.4pt + gray,
  table.header(
    [*标的*], [*fast*], [*slow*], [*cost*], [*年化*], [*Sharpe*], [*MaxDD*], [*备注*],
  ),
  [SPY],  [20], [60], [0],  [3.5%],  [0.5],  [-15%], [默认],
  [SPY],  [10], [30], [0],  [1.2%],  [0.2],  [-22%], [反应快但亏],
  [SPY],  [50], [200], [0], [5.1%],  [0.7],  [-18%], [慢但稳],
  [QQQ],  [20], [60], [0],  [...],   [...],  [...],  [观察],
)

习惯用 *git* 记录每次改参数的版本号：`git commit -m "test SPY 20/60"`。这是科研的 *可复现* 性，回测圈最容易在这件事上栽。

== 小结

第一次跑通后，你能调参数、改标的、看图、改数据源。后面的章节会一步步把这个简陋的回测器变成"做严肃研究"的工具。但请记住：*回测漂亮 ≠ 未来赚钱*。下面几章都是围绕这句话展开的。

== 动手做

+ 跑一次 `uv run quant_starter.py --symbol SPY --start 2010-01-01`，把 `metrics.csv` 的数字抄到上面那张表里。
+ 跑 `--cost-bps 5` 一次，再跑 `--cost-bps 20` 一次，对比年化收益。你会发现"看起来没多少 bps"也能吞掉 1-3% 的年化。
+ 把 `--symbol` 换成 `510300.SS` 跑一次，把图存下来。你会看到 2015、2018、2022 几个大的回撤。*趋势跟踪策略在 A 股上是否有效*——这是 2010 年代很多人讨论的开放问题。
