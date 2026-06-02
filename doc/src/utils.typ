// 公共工具：可被各章引用的排版片段
#import "template.typ": *

// 行内数学：$ ... $
#let m = content => $content$

// 指标术语 → 一致翻译
#let term-en-zh = (
  ("close",       "收盘价"),
  ("open",        "开盘价"),
  ("high",        "最高价"),
  ("low",         "最低价"),
  ("volume",      "成交量"),
  ("OHLCV",       "开高低收量"),
  ("drawdown",    "回撤"),
  ("sharpe",      "夏普比率"),
  ("calmar",      "Calmar 比率"),
  ("vol",         "波动率"),
  ("exposure",    "暴露度"),
  ("lookahead",   "未来信息泄露"),
  ("slippage",    "滑点"),
  ("walkforward", "滚动前推"),
  ("equity",      "净值"),
  ("signal",      "信号"),
  ("position",    "仓位"),
  ("bps",         "基点"),
)

// 章节小节：插入项目内代码片段
#let src(name, lines: none) = {
  let path = "../" + name
  if lines != none {
    raw(block: true, lang: "python", read(path, encoding: none).split("\n").slice(lines.at(0) - 1, lines.at(1)).join("\n"))
  } else {
    raw(block: true, lang: "python", read(path, encoding: none))
  }
}
