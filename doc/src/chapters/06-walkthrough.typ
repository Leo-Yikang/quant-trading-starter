#import "../template.typ": *

// 第 6 章：解读 quant_starter.py 源码

= 解读 quant_starter.py 源码

这章我们逐段过一遍 `quant_starter.py`，把每一段代码和"它在策略里扮演什么角色"对应起来。读完之后你应该能自己改它、加新功能。

== 整体结构

文件大致分七块：

#table(
  columns: (auto, 2fr, 1fr),
  align: (left, left, left),
  stroke: 0.4pt + gray,
  table.header([*行号*], [*功能*], [*对应章节*]),
  [1-29],   [导入、常量、绘图后端设置], [—],
  [40-60],  [结果容器 `Backtest` 数据类], [第 6 章],
  [65-83],  [命令行参数解析],     [第 2 章],
  [88-118], [真实数据加载],       [第 3 章],
  [121-137], [演示数据生成],       [第 3 章],
  [142-193], [回测主循环],        [第 6 章],
  [198-220], [指标计算函数],       [第 8 章],
  [223-244], [打印报告],          [第 7 章],
  [258-302], [matplotlib 画图],    [第 12 章],
  [307-332], [保存输出],          [第 7 章],
  [337-350], [主入口],            [第 7 章],
)

现在分块讲。

== 数据类：把回测结果"打包"

第 40-60 行的 `Backtest` 是一个 `@dataclass`——Python 3.7+ 的语法糖，自动生成 `__init__`、`__repr__` 等方法。它*没有*逻辑，只是一个结构体，把一次回测所有中间产物装一起：

```python
@dataclass
class Backtest:
    symbol: str
    start: date
    end: date
    fast: int
    slow: int
    cost_bps: float
    price: pd.Series
    fast_ma: pd.Series
    slow_ma: pd.Series
    signal: pd.Series
    position: pd.Series
    market_return: pd.Series
    strategy_return: pd.Series
    strategy_equity: pd.Series
    buy_hold_equity: pd.Series
    drawdown: pd.Series
    n_trades: int
    exposure: float
```

*为什么用 dataclass？* 因为回测函数 (`run_backtest`) 一次产生十几个 Series 和几个数字，全部用 return 传出来又丑又容易出错。打包成一个对象后，下面画图、算指标、打报告都从同一个对象里取。

#note[
  仔细看，`Backtest` 里 *所有* Series 的索引（行数）都是一样的。回测正确性的一个隐形前提：*所有时间序列必须严格对齐*。后面画图、算指标都靠这个对齐。
]

== 命令行：`argparse` 的标准用法

第 65-83 行：

```python
def parse_args():
    p = argparse.ArgumentParser(description="...")
    p.add_argument("--symbol", default="SPY", help="...")
    p.add_argument("--start", default="2018-01-01", help="...")
    p.add_argument("--end", default=None, help="...")
    p.add_argument("--fast", type=int, default=20, help="...")
    p.add_argument("--slow", type=int, default=60, help="...")
    p.add_argument("--cost-bps", type=float, default=0.0, help="...")
    p.add_argument("--demo", action="store_true", help="...")
    return p.parse_args()
```

`argparse` 是 Python 标准库，无需安装。每个参数三件套：*flag 名*、*类型*、*默认值*。`--demo` 用了 `action="store_true"`，表示 *出现就是 True，不出现就是 False*——一个布尔开关。

#tip[
  如果你想加新参数，比如 `--position-cap 0.5`，只要加一行：
  ```python
  p.add_argument("--position-cap", type=float, default=1.0,
                 help="Max position fraction (default 1.0).")
  ```
  然后在 `run_backtest` 里接收并使用。命令行工具就是这样一点点长出来的。
]

== 回测核心：80 行的策略逻辑

第 142-193 行是这本书的*核心*，请逐行读：

```python
def run_backtest(df, fast, slow, cost_bps, symbol):
    if fast <= 0 or slow <= 0:
        raise SystemExit("MA windows must be positive integers.")
    if fast >= slow:
        raise SystemExit("Fast window must be strictly smaller than slow window.")
    if len(df) <= slow + 2:
        raise SystemExit(f"Need at least {slow + 3} bars...")
```

四步 *防御性检查*：参数合法、长度够。`raise SystemExit(...)` 直接退出并打印错误信息，等价于 `print(...)` + `sys.exit(1)`。

接着算指标：

```python
    price   = df["close"]
    fast_ma = price.rolling(fast, min_periods=fast).mean()
    slow_ma = price.rolling(slow, min_periods=slow).mean()
```

注意第 155-156 行显式写了 `min_periods=fast`，意思是"前 `fast-1` 个点是 NaN"——避免在数据不足时给出*不真实*的均值（pandas 默认 `min_periods=1`，会在前几个点用少于 N 的数据算均值）。

产生信号：

```python
    signal   = (fast_ma > slow_ma).fillna(False).astype(int)
    position = signal.shift(1).fillna(0).astype(int)
```

*两行决定回测是否正确*：

+ `signal`：在第 t 天收盘后看到的"是否应持仓"判断（0 或 1）。
+ `position`：在第 t 天实际持有的仓位。*整体延后一天*——`shift(1)` 把信号挪到次日生效。第 0 天因为前移后变成 NaN，`.fillna(0)` 设为 0（默认空仓）。

算收益：

```python
    market_return  = price.pct_change().fillna(0.0)
    gross          = position * market_return
```

`gross` 是*不含交易成本*的策略收益。`position * market_return` 是 *逐元素* 相乘：第 t 天仓位是 1，那天的收益就是市场收益；仓位是 0，那天收益就是 0。

算成本：

```python
    cost_rate   = cost_bps / 10_000.0
    trades_per_bar = position.diff().abs().fillna(position.iloc[0])
    cost        = trades_per_bar * cost_rate
    strategy_return = gross - cost
```

交易成本的工程实现：*仓位变化的绝对值* 视为换手。`position.diff()` 是 *逐元素差分*——仓位从 0 变 1 是 +1，从 1 变 0 是 -1。`abs()` 把它们都变成正数。乘以 `cost_rate`（bps 换算成比例）得到当天扣除的成本。

`fillna(position.iloc[0])` 处理首日：第 0 天的 `diff()` 是 NaN，但*实际上*如果初始 position 是 1，相当于"建仓一次"；是 0 则无。源码用一个*近似*——用第 0 天的 position 值填充——它对后续成本影响很小，是工程上的小妥协。

#warn[
  这种"成本 = 仓位变化的绝对值"是 *最简化* 的手续费模型。真实世界的成本是*非线性的*——有最小佣金、买卖价差、冲击成本。第 10 章会展开讲。
]

算资金曲线：

```python
    strategy_equity = (1.0 + strategy_return).cumprod()
    buy_hold_equity = (1.0 + market_return).cumprod()
    drawdown        = strategy_equity / strategy_equity.cummax() - 1.0
```

*三行把"净值曲线"和"回撤"算完*。`cumprod` 是 *复利累计乘积*，起点 1.0，每天乘 (1 + 收益率)。`drawdown` 是 *当前净值 / 历史最高 - 1*，永远 ≤ 0。

最终组装：

```python
    return Backtest(
        symbol=symbol, start=..., end=...,
        fast=fast, slow=slow, cost_bps=cost_bps,
        price=price, fast_ma=fast_ma, slow_ma=slow_ma,
        signal=signal, position=position,
        market_return=market_return, strategy_return=strategy_return,
        strategy_equity=strategy_equity, buy_hold_equity=buy_hold_equity,
        drawdown=drawdown,
        n_trades=int(trades_per_bar.sum()),
        exposure=float(position.mean()),
    )
```

最后两行：*交易次数* = 仓位变化绝对值之和（粗略地等于换手总数）；*暴露度* = 仓位平均值（策略在市场里的时间占比）。

== 指标计算

第 198-220 行的 `_calc_metrics`：

```python
def _calc_metrics(ret, eq):
    if len(ret) < 2:
        return {k: 0.0 for k in ("Total Return", "Annual Return", ...)}
    years    = len(ret) / TRADING_DAYS
    total    = float(eq.iloc[-1] - 1.0)
    ann_ret  = float(eq.iloc[-1] ** (1 / years) - 1.0) if years > 0 else 0.0
    daily_std = ret.std(ddof=1)
    ann_vol  = float(daily_std * math.sqrt(TRADING_DAYS))
    sharpe   = float(ret.mean() / daily_std * math.sqrt(TRADING_DAYS)) if daily_std else 0.0
    max_dd   = float((eq / eq.cummax() - 1.0).min())
    calmar   = float(ann_ret / abs(max_dd)) if max_dd != 0 else 0.0
    win      = float((ret > 0).mean())
    return {...}
```

这一段对应*第 8 章*的所有指标，公式都在那里讲。这里只注意两点工程细节：

+ `daily_std = ret.std(ddof=1)`：用 *样本标准差*（n-1），不是总体。这是金融标准——你*估计*的是真实波动率，分母是 n-1。
+ `ret.iloc[0]` 通常是 0（因为 `pct_change().fillna(0.0)`），不影响指标。但你要知道 *首日没有真实收益*，这是常见的边界处理。

== 报告与画图

第 231-244 行的 `print_report` 是 *格式化输出*——把指标打成对齐的表格。`pct_rows` 这个集合区分了"百分比格式"的行（`Total Return` 等）和"普通数字"的行（`Sharpe` 等）。

第 258-302 行的 `plot_backtest` 我们留到第 12 章细说。

== 主入口：把上面拼起来

第 337-350 行：

```python
def main():
    args = parse_args()
    if args.demo:
        df = load_demo_data()
        symbol = "DEMO"
    else:
        df = load_real_data(args.symbol, args.start, args.end)
        symbol = args.symbol

    bt = run_backtest(df, args.fast, args.slow, args.cost_bps, symbol)
    table = build_metric_table(bt)
    print_report(bt, table)
    save_outputs(bt, table)
    return 0
```

五步：

+ 解析参数
+ 选数据源
+ 跑回测
+ 算指标
+ 打印 + 保存

*线性、没有循环*，这是好代码的标志——你能从上到下读懂它。

== 一些被忽略的细节

+ `matplotlib.use("Agg")`：第 27 行把 matplotlib 设为 *无界面后端*。这样脚本在服务器、CI、SSH 里都能跑，不需要 X server。
+ `from __future__ import annotations`：让类型注解在所有 Python 版本里都能用 `|` 联合（如 `str | None`）。Python 3.10+ 不需要，但加上无害且更通用。
+ `_set_plot_style()` 优雅降级：依次尝试几个 matplotlib style 名，*如果* 装了 seaborn 就用 seaborn，否则用 ggplot，*最后* 走默认。`for ... except OSError: continue` 是经典写法。

== 小结

整个项目 ~355 行，*没有任何黑魔法*。它就是一个 `pandas` 数据流：raw data → 指标 → 信号 → 仓位 → 收益 → 净值 → 画图。所有"策略"都被压缩到了 `run_backtest` 的 50 行里。读懂这段后，剩下的章节都是围绕"怎么把它做扎实"展开。

== 动手做

+ 在 `run_backtest` 里 *临时* 把 `position = signal.shift(1).fillna(0).astype(int)` 改成 `position = signal.fillna(0).astype(int)`，跑一次看 Sharpe 变化。这就是 *偷看未来* 的代价——数字会爆表，但实盘一定做不出来。
+ 加一行日志：在 `run_backtest` 末尾，`return` 之前，打印 `bt.price.index[0]` 和 `bt.price.index[-1]`，确认数据日期范围。
+ 把 `cost_rate` 从 0 改成 5 bps，*手动* 算一下"如果我每年交易 50 次，年度成本是多少"。看你的猜想和实际扣减后收益差多少。
