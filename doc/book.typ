// 主入口：组装整本书
#import "src/template.typ": *

#show: book.with()

// ========== 序章 ==========
#include "src/chapters/00-preface.typ"

// ========== 第一部分：入门篇 ==========
#part-page("入门篇：从一张白纸开始", "一")

#include "src/chapters/01-intro.typ"
#include "src/chapters/02-env.typ"
#include "src/chapters/03-data.typ"
#include "src/chapters/04-pandas.typ"

// ========== 第二部分：第一个策略 ==========
#part-page("第一个策略：双均线回测的完整路径", "二")

#include "src/chapters/05-ma-strategy.typ"
#include "src/chapters/06-walkthrough.typ"
#include "src/chapters/07-first-run.typ"
#include "src/chapters/08-metrics.typ"

// ========== 第三部分：进阶篇 ==========
#part-page("进阶篇：把策略做扎实", "三")

#include "src/chapters/09-pitfalls.typ"
#include "src/chapters/10-costs.typ"
#include "src/chapters/11-params.typ"
#include "src/chapters/12-plot.typ"

// ========== 第四部分：高级篇 ==========
#part-page("高级篇：从单策略到组合", "四")

#include "src/chapters/13-multisymbol.typ"
#include "src/chapters/14-walkfwd.typ"
#include "src/chapters/15-risk.typ"
#include "src/chapters/16-next.typ"

// ========== 附录 ==========
#include "src/chapters/99-appendix.typ"
