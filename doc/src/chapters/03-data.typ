#import "../template.typ": *

// 第 3 章：获取真实行情数据

= 获取真实行情数据

回测的一切始于数据。*错的数据* 比 *没有数据* 更危险——它会给你一个看起来很美的回测曲线，但实盘完全对不上。本章我们用 `yfinance` 抓真实行情，并理解它的局限。

== OHLCV 是什么

任何一根 K 线（日线、分钟线）最少包含五个字段：

#table(
  columns: (auto, 1fr, 1fr),
  align: (left, left, left),
  stroke: 0.4pt + gray,
  table.header([*字段*], [*含义*], [*量化里的常见用途*]),
  [Open],  [开盘价],   [撮合建仓的近似],
  [High],  [最高价],   [波动率、阻力位],
  [Low],   [最低价],   [波动率、止损位],
  [Close], [收盘价],   [最常用的回测价格],
  [Volume], [成交量],  [流动性确认、异常检测],
)

本书策略只用 `Close`（收盘价）。这是经过深思熟虑的选择：

+ 收盘价是市场*共识*价格，没有 tick 噪音。
+ 用收盘价回测、最少未来信息泄露——但你也要付出代价：第 6 章会看到"按收盘价信号、第二天开盘成交"才是正确做法。

#warn[
  `yfinance` 默认返回的"Close"是 *复权后的* 收盘价（已扣除分红和拆股）。本项目用 `auto_adjust=True`，这意味着回测收益率是真实的、考虑分红的。下载时如果不注意这点，分红那天会出现"假下跌"。
]

== 第一次下载数据

打开项目，进入虚拟环境：

```bash
uv run python -c "import yfinance as yf; print(yf.__version__)"
```

如果输出 `0.2.40` 之类的版本号，说明 `yfinance` 装好了。下面抓 SPY（标普 500 ETF）从 2018-01-01 至今的数据：

```python
import yfinance as yf

df = yf.download("SPY", start="2018-01-01", auto_adjust=True, progress=False)
print(df.tail())
```

输出形如：

```
                 Open       High        Low      Close     Volume
Date
2026-05-27   587.21    589.10    586.34    588.45  42200000
2026-05-28   588.50    591.20    587.60    590.10  38500000
2026-05-29   590.12    592.80    589.40    592.05  41000000
2026-06-01   592.05    594.10    591.20    593.70  37800000
2026-06-02   593.80    595.40    592.50    594.95  35200000
```

`df` 是一个 `pandas.DataFrame`，行索引是日期（`DatetimeIndex`），列索引是字段名。这就是后面回测的"原材料"。

#tip[
  想看中国资产？把 ticker 换成：
  - `510300.SS` 沪深 300 ETF
  - `510500.SS` 中证 500 ETF
  - `159915.SZ` 创业板 ETF

  后缀 `.SS` = 上交所，`.SZ` = 深交所。这套命名是 Yahoo Finance 的约定。
]

== 代码里怎么写：看 `load_real_data`

打开 `quant_starter.py` 第 88-118 行的 `load_real_data` 函数。它做三件事：

```python
def load_real_data(symbol, start, end):
    import yfinance as yf
    end_arg = end or datetime.now().strftime("%Y-%m-%d")
    raw = yf.download(symbol, start=start, end=end_arg,
                      auto_adjust=True, progress=False)
    if raw.empty:
        raise SystemExit(f"No data downloaded for {symbol!r}.")
    if isinstance(raw.columns, pd.MultiIndex):
        raw.columns = raw.columns.get_level_values(0)
    if "Close" not in raw.columns:
        raise SystemExit(...)
    close = raw["Close"].astype(float).dropna()
    close.index = pd.DatetimeIndex(pd.to_datetime(close.index).date)
    close.name = "close"
    return close.to_frame()
```

四个细节值得拎出来：

+ *懒加载*：`yfinance` 写在函数里 `import`。这意味着如果你只用 `--demo`，就完全不需要装它，对老机器很友好。
+ *默认值兜底*：`end or datetime.now()` 让用户不传 `--end` 时自动取今天。
+ *MultiIndex 兼容*：当用户只传一个 ticker 时，yfinance 偶尔会返回多层列索引（行为不稳定）。`get_level_values(0)` 拍平它。
+ *只取 Close*：回测只关心价格走势，不需要 OHLCV 全部字段，*只*取一列能让代码清爽、数据小。

== 离线模式：没有网络怎么办

不是所有环境都能联网（公司内网、飞机上、CI 服务器）。`quant_starter.py` 提供了 `--demo` 选项：

```python
def load_demo_data(n_days=1500):
    bars = []
    current = date(2018, 1, 1)
    price = 100.0
    trading_day = 0
    while len(bars) < n_days:
        if current.weekday() < 5:  # 跳过周末
            trend = 0.00018
            cycle = 0.0018 * math.sin(trading_day / 35)
            shock = 0.008 * math.sin(trading_day / 7) + 0.004 * math.cos(trading_day / 17)
            price *= 1 + trend + cycle + shock
            bars.append((current, price))
            trading_day += 1
        current += timedelta(days=1)
```

这段代码用一个确定的"伪随机"函数（三角函数的叠加）造了 1500 个交易日。*确定性* 很重要：每次跑出的数据完全一样，回测结果可复现。

#note[
  学习阶段，*先用 `--demo` 把代码逻辑跑通*，再换真实数据。这能避免你花两小时调试"为什么我信号是反的"，最后发现是 Yahoo Finance 当天挂了。
]

== 数据质量：四件你必须知道的事

=== 1. 生存者偏差

`yfinance` 返回的标普 500 成分股是*当前*还在的。退市的、破产的、被收购的，都不在历史成分股里。如果你直接拿 2010 年的 SPY 数据去回测一个"做多亏损股"策略，会得到虚假的"避开了雷股"的成绩。本书策略都基于 ETF（指数基金），不存在这个问题，但你自己做选股策略时一定要警惕。

=== 2. 复权

分红送股会让原始价格"跳变"。Yahoo Finance 的 `auto_adjust=True` 会自动把历史价格按分红和拆股调整，使曲线*视觉上*连续。本项目用这个模式。代价是：你拿到的"价格"已经不能直接和当时的市场报价对照。

=== 3. 停牌 / 数据缺失

节假日、半日市、临时停牌会让某天没有数据。`dropna()` 是粗暴的修法——直接把缺失那天扔掉。更严谨的做法是用前一交易日的价格 *补全*（`ffill`），但仅对日线策略影响不大。

=== 4. 时区

`yfinance` 的 DatetimeIndex 默认是纽约时间（美股）或本地时间（其他）。本项目第 116 行用 `pd.to_datetime(close.index).date` *只保留日期*、丢掉时间。这个简化对日线策略足够，但分钟线策略必须保留时区。

== 写一个你自己的数据加载器

看完了官方代码，试着写一个支持"本地缓存"的版本：

```python
import os
import pandas as pd
import yfinance as yf

CACHE = "./cache"

def load_with_cache(symbol, start, end=None):
    os.makedirs(CACHE, exist_ok=True)
    cache_file = f"{CACHE}/{symbol}_{start}_{end}.csv"
    if os.path.exists(cache_file):
        return pd.read_csv(cache_file, index_col=0, parse_dates=True)
    df = yf.download(symbol, start=start, end=end,
                     auto_adjust=True, progress=False)
    df.to_csv(cache_file)
    return df
```

下载一次、存 CSV、以后离线都能用。Yahoo Finance 的 API 没有 SLA，频繁请求会触发限流——缓存是工程上必须做的。

== 小结

`yfinance` 几行代码就能拿到真实美股 / A 股 ETF 的日线数据。`auto_adjust=True` 是默认正确选择。离线时用 `--demo` 跑生成数据。数据质量问题是真实交易中最大的坑，本书第 9 章会专门讲"陷阱"。

== 动手做

+ 跑 `uv run python -c "import yfinance as yf; df = yf.download('QQQ', start='2010-01-01', auto_adjust=True, progress=False); print(df.shape)"`，看 QQQ 一共多少行。
+ 把上节的 `load_with_cache` 复制到一个新文件 `my_loader.py`，改成"先看 cache，没有再下"。试两次，看第二次是不是不联网也能跑。
+ 用 `df['Close'].plot()`（在 Jupyter 里）画一张收盘价曲线，体会一下"数据有了，下一步干什么"的兴奋。
