// 共享模板：页面、字体、颜色、代码样式
// 使用方法：#import "template.typ": *

#let project-title = "从零开始学量化交易"
#let project-subtitle = "一个 Python 双均线回测项目的精读之旅"
#let project-author = "lykspeaking"
#let project-date = "2026 年 6 月"

#let cn-serif = ("PingFang SC", "STSong", "Songti SC")
#let cn-sans  = ("PingFang SC", "STHeiti", "Hiragino Sans GB", "Arial Unicode MS")
#let cn-mono  = ("Menlo", "PingFang SC")

// 主模板函数
#let book(
  title: project-title,
  subtitle: project-subtitle,
  author: project-author,
  date: project-date,
  body,
) = {
  // 页面设置：A5，宽松页边距
  set page(
    paper: "a5",
    margin: (x: 2.2cm, y: 2.4cm),
    header: context {
      if counter(page).get().first() > 1 [
        #set text(8pt, fill: gray)
        #grid(
          columns: (1fr, auto, 1fr),
          align: (left, center, right),
          title, [], counter(page).display("1 / 1", both: true),
        )
        #line(length: 100%, stroke: 0.4pt + gray)
      ]
    },
  )

  // 字体
  set text(
    font: cn-serif,
    size: 10.5pt,
    lang: "zh",
    region: "cn",
  )

  // 段落
  set par(
    justify: true,
    leading: 0.7em,
    first-line-indent: 2em,
    spacing: 0.8em,
  )

  // 标题
  set heading(numbering: "1.1")
  show heading.where(level: 1): it => {
    pagebreak(weak: true)
    set text(20pt, weight: "regular", font: cn-sans)
    block(above: 1.2em, below: 1.2em)[
      #counter(heading).display() #h(0.6em) #it.body
    ]
    line(length: 30%, stroke: 0.6pt)
  }
  show heading.where(level: 2): it => {
    set text(14pt, weight: "regular", font: cn-sans)
    block(above: 1.2em, below: 0.8em)[
      #counter(heading).display() #h(0.5em) #it.body
    ]
  }
  show heading.where(level: 3): it => {
    set text(11.5pt, weight: "bold", font: cn-sans)
    block(above: 1em, below: 0.5em)[#it.body]
  }

  // 链接
  show link: set text(fill: blue)

  // 引用
  set quote(block: true)
  show quote.where(block: true): it => {
    block(inset: 1em, it)
  }

  // 代码块
  show raw.where(block: true): it => {
    set text(font: cn-mono, size: 9pt, fill: rgb("#1f2937"))
    block(
      fill: rgb("#f6f8fa"),
      stroke: 0.4pt + rgb("#d1d5db"),
      inset: 0.7em,
      radius: 3pt,
      width: 100%,
      breakable: true,
      it,
    )
  }
  show raw.where(block: false): it => {
    box(
      fill: rgb("#f6f8fa"),
      inset: (x: 2pt, y: 1pt),
      outset: (y: 2pt),
      radius: 2pt,
      text(font: cn-mono, size: 0.9em, it),
    )
  }

  // 列表
  set list(indent: 1.2em, body-indent: 0.6em)
  set enum(indent: 1.2em, body-indent: 0.6em)

  // 标题页
  v(3fr)
  align(center)[
    #text(28pt, font: cn-sans, weight: "regular")[#title]
    #v(1em)
    #text(13pt, fill: gray)[#subtitle]
    #v(3em)
    #text(11pt)[#author]
    #v(0.3em)
    #text(10pt, fill: gray)[#date]
  ]
  pagebreak()

  // 目录
  outline(title: [目录], indent: 1em, depth: 2)
  pagebreak()

  body
}

// 分篇标题页（用于 Part divider）
#let part-page(name, num) = {
  pagebreak()
  v(4fr)
  align(center)[
    #text(11pt, fill: gray)[第 #num 部分]
    #v(0.6em)
    #text(24pt, font: cn-sans)[#name]
  ]
  pagebreak()
}

// 提示框
#let tip(title: "提示", body) = {
  block(
    fill: rgb("#eff6ff"),
    stroke: 0.5pt + rgb("#3b82f6"),
    inset: 0.8em,
    radius: 3pt,
    width: 100%,
  )[
    #text(weight: "bold", fill: rgb("#1d4ed8"))[#title]\
    #v(0.3em)
    #body
  ]
}

#let warn(title: "注意", body) = {
  block(
    fill: rgb("#fef3c7"),
    stroke: 0.5pt + rgb("#f59e0b"),
    inset: 0.8em,
    radius: 3pt,
    width: 100%,
  )[
    #text(weight: "bold", fill: rgb("#b45309"))[#title]\
    #v(0.3em)
    #body
  ]
}

#let note(title: "笔记", body) = {
  block(
    fill: rgb("#f0fdf4"),
    stroke: 0.5pt + rgb("#22c55e"),
    inset: 0.8em,
    radius: 3pt,
    width: 100%,
  )[
    #text(weight: "bold", fill: rgb("#15803d"))[#title]\
    #v(0.3em)
    #body
  ]
}
