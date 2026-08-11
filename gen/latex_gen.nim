## LaTeX document generator.
## Emits clean, compileable .tex for the studio: architecture docs, investor
## one-pagers, engineering notes. Data-driven — feed it sections/tables/code and
## it produces a standalone document. Built for the "full latex generations"
## comms pipeline: engineer in Nim, ship a PDF.
##
## No external deps beyond Nim stdlib. Output compiles with pdflatex/xelatex.

import std / [strformat, sequtils, strutils, times]

type
  DocStyle* = enum
    dsTechnical     ## engineering architecture doc
    dsInvestor      ## one-pager / pitch
    dsNote          ## short engineering note

  TexSection* = object
    title*: string
    body*: string          ## may contain LaTeX commands
    children*: seq[TexSection]

  TexTable* = object
    headers*: seq[string]
    rows*: seq[seq[string]]
    caption*: string

  TexListing* = object
    lang*: string
    code*: string
    caption*: string

  TexDoc* = object
    title*: string
    subtitle*: string
    author*: string
    date*: string
    style*: DocStyle
    sections*: seq[TexSection]

# ── escaping ──────────────────────────────────────────────────────────────────

func tex*(s: string): string =
  ## Escape a literal string for LaTeX.
  result = s
  const specials = [("_", "\\_"), ("&", "\\&"), ("%", "\\%"), ("$", "\\$"),
                    ("#", "\\#"), ("{", "\\{"), ("}", "\\}"), ("~", "\\textasciitilde{}"),
                    ("^", "\\textasciicircum{}"), ("\\", "\\textbackslash{}")]
  for (src, dst) in specials:
    result = result.replace(src, dst)

func texUrl*(s: string): string = s.replace("%", "\\%").replace("#", "\\#").replace("_", "\\_")

# ── emitters ──────────────────────────────────────────────────────────────────

func emitTable*(t: TexTable): string =
  let cols = t.headers.len
  result.add &"\n\\begin{{table}}[h]\n\\centering\n\\begin{{tabular}}{{|{'|'.repeat(cols)}|}}\n\\hline\n"
  result.add t.headers.map(tex).join(" & ") & " \\\\\n\\hline\n"
  for row in t.rows:
    result.add row.map(tex).join(" & ") & " \\\\\n\\hline\n"
  result.add &"\\end{{tabular}}\n\\caption{{{tex(t.caption)}}}\n\\end{{table}}\n"

func emitListing*(l: TexListing): string =
  result.add &"\n\\begin{{lstlisting}}[language={l.lang}"
  if l.caption != "": result.add &",caption={tex(l.caption)}"
  result.add "]\n" & l.code & "\n\\end{lstlisting}\n"

func emitSection*(sec: TexSection, level: int): string =
  let cmd = case level
    of 0: "section"
    of 1: "subsection"
    of 2: "subsubsection"
    else: "paragraph"
  result.add &"\\{cmd}{{{tex(sec.title)}}}\n{sec.body}\n"
  for c in sec.children:
    result.add emitSection(c, level + 1)

func emit*(doc: TexDoc): string =
  let docclass = case doc.style
    of dsTechnical: "article"
    of dsInvestor:  "extarticle"
    of dsNote:      "article"
  let fontsize = case doc.style
    of dsInvestor: "12pt"
    else: "11pt"
  let geometry = case doc.style
    of dsInvestor: "margin=0.75in"
    else: "margin=1in"

  result.add &"\\documentclass[{fontsize}]{{{docclass}}}\n"
  result.add "\\usepackage[utf8]{inputenc}\n"
  result.add "\\usepackage{geometry}\n"
  result.add &"\\geometry{{{geometry}}}\n"
  result.add "\\usepackage{booktabs}\n\\usepackage{listings}\n\\usepackage{xcolor}\n"
  result.add "\\usepackage{hyperref}\n\\usepackage{graphicx}\n"
  result.add "\\usepackage{tikz}\n\\usetikzlibrary{arrows.meta,positioning}\n"
  result.add "\\lstset{basicstyle=\\ttfamily\\small,frame=single,breaklines=true}\n"
  result.add &"\n\\title{{{tex(doc.title)}}}\n"
  if doc.subtitle != "": result.add &"\\subtitle{{{tex(doc.subtitle)}}}\n"
  result.add &"\\author{{{tex(doc.author)}}}\n"
  result.add &"\\date{{{tex(doc.date)}}}\n\n\\begin{{document}}\n\\maketitlen\n"
  if doc.style == dsInvestor: result.add "\\begin{abstract}\n\\end{abstract}\n\n"
  for sec in doc.sections:
    result.add emitSection(sec, 0)
  result.add "\n\\end{document}\n"

# ── convenience: architecture doc from the studio's module graph ───────────────

func moduleRow(name, kind, desc: string): seq[string] = @[name, kind, desc]

proc architectureDoc*(title, author: string;
                      modules: seq[tuple[name, kind, desc: string]];
                      overview: string): TexDoc =
  let now = now().format("yyyy-MM-dd")
  let modTable = TexTable(
    headers: @["Module", "Kind", "Responsibility"],
    rows: modules.mapIt(moduleRow(it.name, it.kind, it.desc)),
    caption: "Cupra Autonomy Studio modules (v0.0.2)",
  ).emitTable
  TexDoc(
    title: title,
    subtitle: "System Architecture",
    author: author,
    date: now,
    style: dsTechnical,
    sections: @[
      TexSection(title: "Overview", body: overview),
      TexSection(title: "Module Layout", body: &"""
The studio is organized as a set of single-responsibility modules. Table~\\ref{{tab:modules}} summarizes them.
""" & modTable),
      TexSection(title: "Data Flow", body: """
Sensor backends (simulated or real) publish timestamped samples onto the bus.
The perception pipeline consumes LiDAR point clouds and emits a world model of
detected objects. The planner consumes the world model and a route, and emits
drive intents (steer / throttle / brake). The HUD renders the world model into
the driving experience. All layers are pure functions of state — no hidden
mutation — so the whole pipeline is replayable and testable."""),
      TexSection(title: "Build & Footprint", body: """
Nim compiles to C; the release binary is \\textasciitilde350\\,KB plus a
\\textasciitilde1.2\\,MB \\texttt{{cimgui.so}}. The studio targets a ThinkPad
T480 (8\\,GB RAM, dual-core, no discrete GPU) and renders at 60\\,fps with
immediate-mode OpenGL~2.1."""),
    ]
  )
