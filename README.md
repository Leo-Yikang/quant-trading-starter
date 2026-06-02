# Quant Trading Starter

一个零基础量化交易入门小项目：用 Python 回测一个简单的双均线策略，并画图。

> 仅用于学习，不构成投资建议。回测结果不代表未来收益。

## 你会学到什么

- 如何用 `yfinance` 下载真实历史行情
- 如何用 `pandas` 计算移动平均线
- 如何生成买卖信号并避免「偷看未来」
- 如何做最小可用回测
- 如何看年化收益、最大回撤、夏普比率、Calmar 等指标
- 如何用 `matplotlib` 画资金曲线、回撤图

## 项目结构

```text
quant-trading-starter/
  pyproject.toml        # uv / pip 通用项目配置
  requirements.txt      # pip 兼容的依赖列表
  .python-version       # uv 用来选 Python 版本
  quant_starter.py      # 主脚本：一个文件搞定
  output/
    equity_curve.png    # matplotlib 3 面板图（价格+均线 / 资金曲线 / 回撤）
    backtest_result.csv # 每日明细
    metrics.csv         # 策略 vs 买入持有的指标对比
```

## 第一次运行

### 用 `uv`（推荐）

```bash
cd ~/projects/git/mine/quant-trading-starter
uv sync                           # 装依赖到 .venv
uv run quant_starter.py --demo    # 跑离线 demo，不需联网
```

### 用 `pip`

```bash
cd ~/projects/git/mine/quant-trading-starter
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
python quant_starter.py --demo
```

## 跑真实数据

默认就会从 Yahoo Finance 拉真实行情，不需要任何额外参数：

```bash
uv run quant_starter.py --symbol SPY --start 2018-01-01
```

支持的标的（任何 Yahoo Finance 上有的代码都行）：

```bash
uv run quant_starter.py --symbol SPY    # 标普 500 ETF
uv run quant_starter.py --symbol QQQ    # 纳斯达克 100 ETF
uv run quant_starter.py --symbol 510300.SS  # 沪深 300 ETF（上海）
```

## 策略规则

默认使用 20 日均线和 60 日均线：

- 当短期均线 > 长期均线 → 第二天开盘持有
- 当短期均线 ≤ 长期均线 → 第二天开盘空仓
- 信号延迟一天执行，避免偷看未来

可以自己改参数：

```bash
uv run quant_starter.py --demo --fast 10 --slow 40
uv run quant_starter.py --symbol QQQ --fast 50 --slow 200
```

也可以加交易成本（按 round-trip 收，1 bp = 0.01%）：

```bash
uv run quant_starter.py --symbol SPY --cost-bps 5
```

## 重点看哪些指标

- `Total Return`：总收益
- `Annual Return`：年化收益
- `Annual Vol`：年化波动率
- `Sharpe`：夏普比率，越高通常越好
- `Max DD`：最大回撤，越小越稳
- `Calmar`：年化收益 / |最大回撤|
- `Win %`：日收益为正的占比
- `Trades`：交易次数
- `Exposure`：策略在市场里的时间占比

## 下一步练习

1. 把 `--cost-bps` 调到 `5` 或 `10`，看看手续费对收益的影响
2. 比较 `SPY`、`QQQ`、`TLT`、`GLD` 的策略表现
3. 尝试 `10/50`、`20/100`、`50/200` 不同均线组合
4. 在策略里加一个过滤器，比如只在 200 日均线之上才做多
5. 把单标的策略扩展成 ETF 轮动策略
6. 把多组参数画在一张「参数热力图」上找最优组合
