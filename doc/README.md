# 从零开始学量化交易 — Typst 教程书

这本书围绕项目 `quant-trading-starter`（一个 ~355 行的双均线回测脚本）展开，从零基础讲到能独立做严肃量化研究。

## 目录结构

```text
doc/
├── README.md                 ← 你正在读
├── book.typ                  ← Typst 主入口
└── src/
    ├── template.typ          ← 共享排版模板
    ├── utils.typ             ← 工具
    └── chapters/             ← 16 章 + 前言 + 附录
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

## 编译

### 用 `typst` CLI

```bash
# 推荐：装 typst（一个二进制，零依赖）
brew install typst        # macOS
winget install Typst.Typst  # Windows
# 或从 GitHub releases 下载：https://github.com/typst/typst/releases

cd doc
typst compile book.typ book.pdf
```

输出 `book.pdf`，约 200-250 页。

### 实时预览

```bash
typst watch book.typ
```

打开浏览器访问 `http://localhost:3000` 即可热重载。

### 用 `typst.toml` 管理字体

如果你的系统没有思源宋体/思源黑体（中文显示为方块），可以加一个 `doc/typst.toml`：

```toml
[[font]]
path = "/path/to/SourceHanSerifSC-Regular.otf"
```

或在 `template.typ` 里改字体列表。

## 章节速览

#table(
  columns: (auto, 1fr),
  align: (left, left),
  stroke: 0.4pt + gray,
  table.header([*章节*], [*主题*]),
  [前言],     [为什么写这本书，给谁看],
  [1],  [什么是量化交易],
  [2],  [环境搭建：uv + Python + 编辑器],
  [3],  [获取行情：yfinance],
  [4],  [pandas 时间序列基础],
  [5],  [双均线策略原理],
  [6],  [`quant_starter.py` 源码逐行解读],
  [7],  [第一次回测：跑通、看输出、调参],
  [8],  [读懂回测指标：Sharpe, Max DD, Calmar],
  [9],  [回测的 10 个陷阱],
  [10], [交易成本与滑点],
  [11], [参数扫描与过拟合],
  [12], [画一张合格的回测图],
  [13], [多标的与组合],
  [14], [滚动前推（Walk-Forward）],
  [15], [仓位与风险管理],
  [16], [从回测到实盘],
  [附录],    [指标速查、参数表、术语、延伸阅读],
)

## 写作约定

+ 中英对照：术语首次出现时给出英文原文。
+ 代码块：所有 Python 代码都 *应* 可直接 `uv run` 跑通。
+ 警示框：`#warn` 标红、`#tip` 标蓝、`#note` 标绿。
+ 公式：行内用 `$ ... $`，独立公式块用 `#m[...]` 包装。

## 排版说明

+ 字体：思源宋体（正文）+ 思源黑体（标题）+ 思源等宽（代码）。
+ 页面：A5，2.2cm 边距，~10.5pt 正文。
+ 编号：`1.1`、`1.2.3` 三级。
+ 颜色：策略 = 蓝、基准 = 灰、回撤 = 红。

如果想改成 A4 排版，把 `template.typ` 里的 `paper: "a5"` 改成 `paper: "a4"` 即可。

## 反馈

+ 书里发现错别字或技术错误 → 在项目 issue 提。
+ 章节顺序、内容深度有建议 → 提 issue 讨论。
+ 想贡献新章节 → 提 PR。

## 许可

本书文本采用 CC BY-NC-SA 4.0 协议。代码示例采用 MIT 协议（同项目）。
