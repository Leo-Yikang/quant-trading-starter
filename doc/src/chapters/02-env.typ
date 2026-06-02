#import "../template.typ": *

// 第 2 章：搭建你的 Python 环境

= 搭建你的 Python 环境

写量化代码前，必须把"装包"这件事做对。新手最大的时间黑洞不在写代码，而在某个包没装上、版本对不上、虚拟环境混乱。这一章我们用 `uv` 一次解决：Python 版本、依赖管理、虚拟环境、运行脚本。

== 为什么用 `uv`

传统上 Python 新手会用 `pip` + `venv`，工作流长这样：

```bash
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
```

这套能用，但有两个常见问题：

+ 装包慢。从 PyPI 拉大包（pandas、numpy）能慢到让人去泡咖啡。
+ Python 版本不一致。你电脑上是 3.11，公司电脑是 3.10，某个语法不能用。

`uv` 是用 Rust 写的下一代 Python 包管理工具，把这两件事一起解决了：

+ *快*：并行下载、缓存、二进制分发，比 pip 快 10-100 倍。
+ *稳*：`.python-version` 锁住解释器版本，跨机器复现。
+ *简单*：一个二进制替代 `pip` + `venv` + `pyenv` 三个工具。

#tip[
  如果你之前没装过 `uv`，一行搞定：
  ```bash
  curl -LsSf https://astral.sh/uv/install.sh | sh
  ```
  装完后重启终端，让 `~/.cargo/bin` 出现在 `PATH` 里。
]

== 本项目的环境

打开项目根目录的 `pyproject.toml`：

```toml
[project]
name = "quant-trading-starter"
version = "0.2.0"
requires-python = ">=3.11"
dependencies = [
  "pandas>=2.0",
  "yfinance>=0.2.40",
  "matplotlib>=3.8",
]
```

四个字段把整个项目讲清楚了：

#table(
  columns: (auto, 1fr),
  align: (left, left),
  stroke: 0.4pt + gray,
  table.header([*字段*], [*含义*]),
  [name],       [项目名，无关紧要],
  [version],    [项目版本，按语义化版本约定],
  [requires-python], [最低 Python 版本：3.11],
  [dependencies],   [运行时依赖：pandas、yfinance、matplotlib],
)

另外两个文件也很重要：

- `.python-version`：写的是 `3.12`。`uv` 会自动下载并使用这个版本。
- `requirements.txt`：老式 `pip` 兼容列表，新项目可以忽略。
- `uv.lock`：依赖的精确锁文件，类似 `package-lock.json`，别手动改它。

== 第一次同步

进入项目目录，执行：

```bash
cd ~/projects/git/mine/quant-trading-starter
uv sync
```

你会看到 `uv` 先下载 Python 3.12，再装 pandas、yfinance、matplotlib，最后在 `.venv/` 目录生成虚拟环境。`uv` 的输出通常 10-30 秒就跑完，比传统方式快一个数量级。

== 跑第一个命令

```bash
uv run quant_starter.py --demo
```

`uv run` 会自动激活虚拟环境，再执行后面的命令。`--demo` 让程序用一段生成数据跑回测，不联网。预期输出形如：

```
Backtest: DEMO
Period:   2018-01-01 → 2023-12-31  (1500 bars)
Strategy: MA(20) / MA(60)  |  cost: 0.0 bps
Trades:   24  |  Exposure: 67.2%

Metric          Strategy  Buy & Hold
----------------------------------------
Total Return      18.42%      24.61%
Annual Return      3.45%       4.50%
...
```

如果 `output/equity_curve.png` 出现了，说明整个工具链是通的。

#warn[
  如果 `uv run` 报"command not found"，先检查终端的 `PATH` 是否包含 `~/.cargo/bin`（macOS/Linux）或 `C:\Users\你\.cargo\bin`（Windows）。一种简单的处理：把 `export PATH="$HOME/.cargo/bin:$PATH"` 加到 `~/.zshrc`。
]

== 项目目录约定

现在你有了：

```text
quant-trading-starter/
├── .python-version        # uv 用这个选解释器
├── pyproject.toml         # 项目元数据 + 依赖
├── requirements.txt       # pip 兼容（可选）
├── uv.lock                # uv 锁文件，自动生成
├── quant_starter.py       # 唯一脚本
├── output/                # 脚本运行时生成
│   ├── equity_curve.png
│   ├── backtest_result.csv
│   └── metrics.csv
├── .venv/                 # 虚拟环境（别提交进 git）
└── doc/                   # 你正在读的这本书
```

`.venv` 是个黑盒，里头有几百兆字节的包，*不要*提交到 git。在 `.gitignore` 里加一行 `\.venv/` 是行业惯例。

== 装一个编辑器

命令行能跑，但写代码用编辑器更舒服。两个推荐：

#table(
  columns: (auto, 1fr, 1fr),
  align: (left, left, left),
  stroke: 0.4pt + gray,
  table.header([*编辑器*], [*优点*], [*适合谁*]),
  [VS Code],  [免费、扩展丰富、Python 插件成熟], [所有人],
  [PyCharm CE], [开箱即用、调试器专业], [习惯 JetBrains 风格的人],
)

最小配置：

- 装 *Python* 扩展（VS Code）或 *Python Community* 插件（PyCharm）。
- 选解释器为 `.venv/bin/python`（VS Code 快捷键 `Cmd+Shift+P` → "Python: Select Interpreter"）。
- 打开 `quant_starter.py`，左边行号变彩色就是语法高亮生效了。

== 装一个交互工具

光有编辑器不够。研究量化时最自然的姿势是"边写边跑、看变量"。强烈推荐 *Jupyter*：

```bash
uv add --dev jupyter
uv run jupyter lab
```

`uv add --dev jupyter` 把 jupyter 加到开发依赖（不污染主环境）。`uv run jupyter lab` 在浏览器里打开一个交互笔记本。下章开始抓数据时我们再细说怎么用。

#note[
  用 `uv add` 加的包会同时写进 `pyproject.toml` 的 `dependencies` 或 `[dependency-groups].dev` 下，并自动更新 `uv.lock`。不要手动编辑 `uv.lock`。
]

== 小结

`uv` 把 Python 环境的所有痛点压缩成三个命令：`uv sync`、`uv run`、偶尔的 `uv add`。这种"少即是多"的工具选择是后面写代码的基调：我们也尽量用最少的库、最简单的代码来表达策略逻辑。

== 动手做

+ 在终端跑 `uv run quant_starter.py --demo`，确认输出文件在 `output/` 出现。
+ 把 `--fast` 改成 10，`--slow` 改成 40，再跑一次，看指标变化。
+ 在 `pyproject.toml` 的 `dependencies` 里加一行 `"numpy>=1.26"`，跑 `uv sync`，观察 `uv.lock` 变化。
