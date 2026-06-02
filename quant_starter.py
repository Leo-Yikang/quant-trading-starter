#!/usr/bin/env python3
"""A small moving-average backtest for quant trading beginners.

Pulls real OHLCV data from Yahoo Finance, runs a simple fast/slow
moving-average crossover strategy, and writes:

  - output/equity_curve.png   (matplotlib 3-panel chart)
  - output/backtest_result.csv
  - output/metrics.csv

A ``--demo`` flag falls back to a deterministic synthetic series so you
can verify the pipeline end-to-end without network access.
"""

from __future__ import annotations

import argparse
import math
import sys
from dataclasses import dataclass
from datetime import date, datetime, timedelta
from pathlib import Path

import pandas as pd

import matplotlib
matplotlib.use("Agg")  # headless backend; works without a display
import matplotlib.dates as mdates
import matplotlib.pyplot as plt


# ---------- Constants ----------

OUTPUT_DIR = Path("output")
TRADING_DAYS = 252


# ---------- Result container ----------

@dataclass
class Backtest:
    """One backtest run. All series share a DatetimeIndex aligned to ``price``."""
    symbol: str
    start: date
    end: date
    fast: int
    slow: int
    cost_bps: float
    price: pd.Series
    fast_ma: pd.Series
    slow_ma: pd.Series
    signal: pd.Series           # 0/1; raw signal at close t
    position: pd.Series         # 0/1; delayed (executed at t+1)
    market_return: pd.Series
    strategy_return: pd.Series
    strategy_equity: pd.Series
    buy_hold_equity: pd.Series
    drawdown: pd.Series
    n_trades: int
    exposure: float             # fraction of days in market


# ---------- CLI ----------

def parse_args() -> argparse.Namespace:
    p = argparse.ArgumentParser(
        description="Backtest a moving-average strategy on real market data."
    )
    p.add_argument("--symbol", default="SPY",
                   help="Yahoo Finance ticker (e.g. SPY, QQQ, 510300.SS).")
    p.add_argument("--start", default="2018-01-01",
                   help="Start date (YYYY-MM-DD).")
    p.add_argument("--end", default=None,
                   help="End date (YYYY-MM-DD). Defaults to today.")
    p.add_argument("--fast", type=int, default=20,
                   help="Fast MA window in trading days.")
    p.add_argument("--slow", type=int, default=60,
                   help="Slow MA window in trading days.")
    p.add_argument("--cost-bps", type=float, default=0.0,
                   help="Round-trip transaction cost in basis points (1 bp = 0.01%%).")
    p.add_argument("--demo", action="store_true",
                   help="Use a deterministic synthetic series instead of downloading.")
    return p.parse_args()


# ---------- Data loading ----------

def load_real_data(symbol: str, start: str, end: str | None) -> pd.DataFrame:
    """Download adjusted close prices from Yahoo Finance."""
    try:
        import yfinance as yf
    except ImportError as exc:
        raise SystemExit(
            "yfinance is required for real data. Install with:\n"
            "  uv pip install yfinance pandas matplotlib\n"
            "or run with --demo to use generated data."
        ) from exc

    end_arg = end or datetime.now().strftime("%Y-%m-%d")
    raw = yf.download(symbol, start=start, end=end_arg,
                      auto_adjust=True, progress=False)
    if raw.empty:
        raise SystemExit(
            f"No data downloaded for {symbol!r}. "
            f"Check the ticker, the date range, or your network."
        )

    # yfinance can return MultiIndex columns even for a single ticker.
    if isinstance(raw.columns, pd.MultiIndex):
        raw.columns = raw.columns.get_level_values(0)

    if "Close" not in raw.columns:
        raise SystemExit(f"Downloaded data for {symbol!r} has no 'Close' column.")

    close = raw["Close"].astype(float).dropna()
    close.index = pd.DatetimeIndex(pd.to_datetime(close.index).date)
    close.name = "close"
    return close.to_frame()


def load_demo_data(n_days: int = 1500) -> pd.DataFrame:
    """Deterministic synthetic series that vaguely resembles an equity curve."""
    bars: list[tuple[date, float]] = []
    current = date(2018, 1, 1)
    price = 100.0
    trading_day = 0
    while len(bars) < n_days:
        if current.weekday() < 5:
            trend = 0.00018
            cycle = 0.0018 * math.sin(trading_day / 35)
            shock = 0.008 * math.sin(trading_day / 7) + 0.004 * math.cos(trading_day / 17)
            price *= 1 + trend + cycle + shock
            bars.append((current, price))
            trading_day += 1
        current += timedelta(days=1)
    idx = pd.DatetimeIndex([d for d, _ in bars])
    return pd.DataFrame({"close": [p for _, p in bars]}, index=idx)


# ---------- Backtest ----------

def run_backtest(df: pd.DataFrame, fast: int, slow: int,
                 cost_bps: float, symbol: str) -> Backtest:
    """Run the MA crossover backtest and return all intermediate series."""
    if fast <= 0 or slow <= 0:
        raise SystemExit("MA windows must be positive integers.")
    if fast >= slow:
        raise SystemExit("Fast window must be strictly smaller than slow window.")
    if len(df) <= slow + 2:
        raise SystemExit(
            f"Need at least {slow + 3} bars for MA({fast}/{slow}); got {len(df)}."
        )

    price = df["close"]
    fast_ma = price.rolling(fast, min_periods=fast).mean()
    slow_ma = price.rolling(slow, min_periods=slow).mean()

    # raw signal at close t; position is delayed one bar to avoid peeking ahead
    signal = (fast_ma > slow_ma).fillna(False).astype(int)
    position = signal.shift(1).fillna(0).astype(int)

    market_return = price.pct_change().fillna(0.0)
    gross = position * market_return

    cost_rate = cost_bps / 10_000.0
    trades_per_bar = position.diff().abs().fillna(position.iloc[0])
    cost = trades_per_bar * cost_rate
    strategy_return = gross - cost

    strategy_equity = (1.0 + strategy_return).cumprod()
    buy_hold_equity = (1.0 + market_return).cumprod()
    drawdown = strategy_equity / strategy_equity.cummax() - 1.0

    return Backtest(
        symbol=symbol,
        start=df.index[0].date(),
        end=df.index[-1].date(),
        fast=fast,
        slow=slow,
        cost_bps=cost_bps,
        price=price,
        fast_ma=fast_ma,
        slow_ma=slow_ma,
        signal=signal,
        position=position,
        market_return=market_return,
        strategy_return=strategy_return,
        strategy_equity=strategy_equity,
        buy_hold_equity=buy_hold_equity,
        drawdown=drawdown,
        n_trades=int(trades_per_bar.sum()),
        exposure=float(position.mean()),
    )


# ---------- Metrics ----------

def _calc_metrics(ret: pd.Series, eq: pd.Series) -> dict[str, float]:
    if len(ret) < 2:
        return {k: 0.0 for k in
                ("Total Return", "Annual Return", "Annual Vol",
                 "Sharpe", "Max DD", "Calmar", "Win %")}
    years = len(ret) / TRADING_DAYS
    total = float(eq.iloc[-1] - 1.0)
    ann_ret = float(eq.iloc[-1] ** (1 / years) - 1.0) if years > 0 else 0.0
    daily_std = ret.std(ddof=1)
    ann_vol = float(daily_std * math.sqrt(TRADING_DAYS))
    sharpe = float(ret.mean() / daily_std * math.sqrt(TRADING_DAYS)) if daily_std else 0.0
    max_dd = float((eq / eq.cummax() - 1.0).min())
    calmar = float(ann_ret / abs(max_dd)) if max_dd != 0 else 0.0
    win = float((ret > 0).mean())
    return {
        "Total Return": total,
        "Annual Return": ann_ret,
        "Annual Vol": ann_vol,
        "Sharpe": sharpe,
        "Max DD": max_dd,
        "Calmar": calmar,
        "Win %": win,
    }


def build_metric_table(bt: Backtest) -> pd.DataFrame:
    s = _calc_metrics(bt.strategy_return, bt.strategy_equity)
    b = _calc_metrics(bt.market_return, bt.buy_hold_equity)
    return pd.DataFrame({"Strategy": s, "Buy & Hold": b})


# ---------- Reporting ----------

def print_report(bt: Backtest, table: pd.DataFrame) -> None:
    pct_rows = {"Total Return", "Annual Return", "Annual Vol", "Max DD", "Win %"}
    print(f"\nBacktest: {bt.symbol}")
    print(f"Period:   {bt.start} → {bt.end}  ({len(bt.price)} bars)")
    print(f"Strategy: MA({bt.fast}) / MA({bt.slow})  |  cost: {bt.cost_bps} bps")
    print(f"Trades:   {bt.n_trades}  |  Exposure: {bt.exposure:.1%}\n")

    print(f"{'Metric':<16}{'Strategy':>12}{'Buy & Hold':>12}")
    print("-" * 40)
    for k, row in table.iterrows():
        if k in pct_rows:
            print(f"{k:<16}{row['Strategy']:>11.2%}{row['Buy & Hold']:>11.2%}")
        else:
            print(f"{k:<16}{row['Strategy']:>12.2f}{row['Buy & Hold']:>12.2f}")


# ---------- Plotting ----------

def _set_plot_style() -> None:
    for style in ("seaborn-v0_8-whitegrid", "seaborn-whitegrid", "ggplot"):
        try:
            plt.style.use(style)
            return
        except OSError:
            continue


def plot_backtest(bt: Backtest, path: Path) -> None:
    """Render a 3-panel matplotlib chart: price+MAs, equity curve, drawdown."""
    _set_plot_style()
    fig, (ax_price, ax_eq, ax_dd) = plt.subplots(
        3, 1, figsize=(12, 9), sharex=True,
        gridspec_kw={"height_ratios": [3, 2, 1.2]},
    )

    # panel 1: price + MAs + long-period shading
    ax_price.plot(bt.price.index, bt.price.values,
                  color="#111827", linewidth=1.3, label="Close")
    ax_price.plot(bt.fast_ma.index, bt.fast_ma.values,
                  color="#2563eb", linewidth=1.1, label=f"MA {bt.fast}")
    ax_price.plot(bt.slow_ma.index, bt.slow_ma.values,
                  color="#dc2626", linewidth=1.1, label=f"MA {bt.slow}")
    in_pos = bt.position.values == 1
    ax_price.fill_between(bt.price.index, bt.price.values,
                          where=in_pos, color="#2563eb",
                          alpha=0.08, step="mid", label="Long")
    title = f"{bt.symbol}  —  MA({bt.fast}/{bt.slow}) crossover"
    ax_price.set_title(title, fontsize=14, fontweight="bold", loc="left")
    ax_price.set_ylabel("Price")
    ax_price.legend(loc="upper left", frameon=False, ncols=4)

    # panel 2: equity curve
    ax_eq.plot(bt.strategy_equity.index, bt.strategy_equity.values,
               color="#2563eb", linewidth=1.6, label="Strategy")
    ax_eq.plot(bt.buy_hold_equity.index, bt.buy_hold_equity.values,
               color="#64748b", linewidth=1.3, linestyle="--", label="Buy & Hold")
    ax_eq.axhline(1.0, color="#9ca3af", linewidth=0.7, linestyle=":")
    ax_eq.set_ylabel("Equity (start = 1.0)")
    ax_eq.legend(loc="upper left", frameon=False)

    # panel 3: drawdown
    ax_dd.fill_between(bt.drawdown.index, bt.drawdown.values, 0.0,
                       color="#dc2626", alpha=0.35, linewidth=0)
    ax_dd.set_ylabel("Drawdown")
    ax_dd.yaxis.set_major_formatter(plt.FuncFormatter(lambda v, _: f"{v:.0%}"))

    ax_dd.xaxis.set_major_locator(mdates.YearLocator())
    ax_dd.xaxis.set_major_formatter(mdates.DateFormatter("%Y"))
    fig.autofmt_xdate()
    fig.tight_layout()
    fig.savefig(path, dpi=150, bbox_inches="tight")
    plt.close(fig)


# ---------- Output ----------

def save_outputs(bt: Backtest, table: pd.DataFrame) -> None:
    OUTPUT_DIR.mkdir(exist_ok=True)
    csv_path = OUTPUT_DIR / "backtest_result.csv"
    png_path = OUTPUT_DIR / "equity_curve.png"
    metrics_path = OUTPUT_DIR / "metrics.csv"

    out = pd.DataFrame({
        "date": bt.price.index.strftime("%Y-%m-%d"),
        "close": bt.price.values,
        f"ma_{bt.fast}": bt.fast_ma.values,
        f"ma_{bt.slow}": bt.slow_ma.values,
        "signal": bt.signal.values,
        "position": bt.position.values,
        "market_return": bt.market_return.values,
        "strategy_return": bt.strategy_return.values,
        "buy_hold_equity": bt.buy_hold_equity.values,
        "strategy_equity": bt.strategy_equity.values,
        "drawdown": bt.drawdown.values,
    })
    out.to_csv(csv_path, index=False, float_format="%.6f")
    plot_backtest(bt, png_path)
    table.to_csv(metrics_path, float_format="%.6f")

    print(f"\nSaved chart:    {png_path}")
    print(f"Saved data:     {csv_path}")
    print(f"Saved metrics:  {metrics_path}")


# ---------- Main ----------

def main() -> int:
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


if __name__ == "__main__":
    sys.exit(main())
