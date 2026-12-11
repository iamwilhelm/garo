# Visual grammar survey — the alphabet of charts and diagrams

Status: a survey of how existing systems break pictures into parts, and an inventory of
those parts. It records no design decisions. Garo's visual layer is designed in spec §10A,
which marks each part as decided, proposed or kept. Written 2026-12-04.

## 1. Why this survey

Garo computes data. It has a display sink, 보인다 (boinda, "displays"), and the spec says a
displayed signal is a live view (§7.2). But nothing in the language describes a picture.

Spec §10A designs a visual layer. Its aims, recorded as D114, shape what this survey looks
for:

1. **Composed, not enumerated.** A bar chart is not one primitive. It is built from smaller
   parts, so the same parts also build a bar-and-line chart, sibling (grouped) bars or a
   scatter plot.
2. **Idioms for the common cases.** A bar chart, a line chart or an XY plot is a short, known
   phrase made of those parts, the way APL programmers keep lists of idioms.
3. **The result is data.** A chart is a declarative description, not an SVG or a PNG. Garo
   can inspect it and transform it like any other value.
4. **Many renderers.** One intermediate representation (IR) is drawn by several targets:
   ASCII for a terminal, SVG for a browser, or a hand-off to Mermaid, Vega-Lite or Graphviz,
   which then do their own drawing.

To design that layer, we first need its alphabet. This survey takes inventory of how the
main systems break pictures into parts, then lists the parts, then rebuilds the common chart
and diagram types from them.

## 2. Terms used below

- **Mark**: a geometric primitive drawn once per data item, or once per group. A point, a
  line, a rectangle, an arc, a text label.
- **Channel** (also "visual variable" or "aesthetic"): a property of a mark that can carry a
  data value. Horizontal position, vertical position, length, color, size, shape.
- **Encoding**: one assignment of a data field to a channel. "Date goes on x."
- **Scale**: the function that turns a data value into a channel value. A linear scale turns
  revenue into pixels; an ordinal color scale turns a region name into a color.
- **Coordinate system**: how the two position channels become a place on the page.
  Cartesian, polar or a map projection.
- **Position adjustment**: a rule that moves marks that would overlap. Stacking, dodging
  (placing siblings side by side) and normalizing to 100%.
- **Layout**: an algorithm that computes positions the data does not give directly. A tree
  layout, a force-directed graph layout, a treemap.
- **Guide**: the parts that explain the encoding. Axes, legends, gridlines, titles.
- **Composition**: putting several views together. Layering one over another, placing them
  side by side, or repeating one view per group (small multiples, also called faceting).
- **Idiom**: a named, reusable combination of the above. Tamara Munzner uses the word this
  way: a bar chart, a box plot and a node-link diagram are idioms.
- **Scene graph**: a fully positioned list of drawable shapes, with every coordinate
  computed. SVG is one serialization of a scene graph.

## 3. How the major systems break it down

### 3.1 Bertin, *Semiology of Graphics* (1967)

The first systematic alphabet. Bertin names three marks (point, line, area) and seven visual
variables: the two planar position dimensions, size, value (lightness), texture, color (hue),
orientation and shape. He also classed each variable by what it can show: whether it
separates groups, orders them or conveys quantities.

Takeaway: the alphabet is small. Three mark kinds times a handful of channels already covers
most of print cartography and statistics.

### 3.2 Cleveland & McGill (1984), Mackinlay (1986): channels are not equal

Cleveland and McGill measured how accurately people read quantities from each channel. The
ranking, best first: position on a common scale, position on unaligned scales, length, angle
and slope, area, volume, then color lightness and saturation. Mackinlay extended the ranking
to categories and ordered data and used it to pick encodings automatically. For categories,
position comes first, then hue, then shape.

Takeaway: the alphabet has an effectiveness order. A system can choose a good default
channel for a field from its type, which is what Vega-Lite and Tableau do.

### 3.3 Wilkinson, *The Grammar of Graphics* (1999, 2005)

The source of the "grammar" idea. A graphic is a specification with six parts: DATA, TRANS
(variable transforms), SCALE, COORD, ELEMENT and GUIDE. Elements are geometric: point,
line, area, interval (a bar), path, polygon, schema (a box plot), contour and edge.

The part most relevant to Garo is Wilkinson's **algebra** over variables:

| Operator | Name | Meaning |
| --- | --- | --- |
| `A * B` | cross | every combination of A and B: a 2-D frame, or a grid of panels |
| `A / B` | nest | A within B: values of A grouped under each B |
| `A + B` | blend | A and B in the same position: two series sharing an axis |

Takeaway: frames and panel layouts come from an algebra over fields, not from chart types.

### 3.4 ggplot2, the layered grammar (Wickham, 2010)

Wilkinson's grammar rebuilt as layers. A plot is a list of layers, and each layer has data,
aesthetic mappings, a geom (the mark), a stat (a transform such as binning or counting) and
a position adjustment: `identity`, `stack`, `fill` (stack normalized to 100%), `dodge`
(siblings side by side), `jitter` (small random offsets) or `nudge`. Scales, a coordinate
system (`cartesian`, `flip`, `polar`, map projections), facets (`wrap`, `grid`) and a theme
apply to the whole plot.

Takeaway: grouped bars, stacked bars and 100% bars are one bar chart with three position
adjustments. The adjustment is its own dimension, not a new chart type.

### 3.5 Vega-Lite (Satyanarayan et al., 2017)

A JSON grammar built on Vega, which is built on D3's modules. A **unit view** has data,
transforms, a mark and an encoding. Views combine with four **composition operators**:
`layer`, `concat` (with `hconcat` and `vconcat`), `facet` and `repeat`. Interaction is a
separate part, called parameters or selections.

- Marks: `arc`, `area`, `bar`, `circle`, `geoshape`, `image`, `line`, `point`, `rect`,
  `rule`, `square`, `text`, `tick`, `trail`. Composite marks expand into several marks:
  `boxplot`, `errorbar`, `errorband`.
- Encoding channels: `x`, `y`, `x2`, `y2`, `xOffset`, `yOffset`, `theta`, `theta2`,
  `radius`, `radius2`, `longitude`, `latitude`, `color`, `fill`, `stroke`, `opacity`,
  `strokeWidth`, `strokeDash`, `size`, `angle`, `shape`, `text`, `tooltip`, `href`,
  `detail`, `order`, `row`, `column`, `facet`. Grouped bars use `xOffset`.
- Transforms: `aggregate`, `bin`, `calculate`, `density`, `extent`, `filter`, `flatten`,
  `fold`, `impute`, `joinaggregate`, `loess`, `lookup`, `pivot`, `quantile`, `regression`,
  `sample`, `stack`, `timeUnit`, `window`.

Takeaway: Vega-Lite carries its own small query language (the transform list) because JSON
cannot compute. Garo already is that query language (§6.1).

### 3.6 D3 (Bostock et al., 2011)

D3 is not a grammar of charts. It is a toolkit for binding data to document elements, plus
helpers:

- **Selections and the data join.** You select elements, bind an array of data to them by
  key, and then handle three sets: *enter* (data with no element yet), *update* (data with
  an element) and *exit* (elements whose data is gone).
- **Scales**: linear, power, log, time, sequential, diverging, quantize, quantile,
  threshold, ordinal, band and point.
- **Shape generators**: line, area, arc, pie, stack, symbol, link, with curve interpolators.
  Each returns a function that produces an SVG path string.
- **Layouts**: hierarchy (tree, cluster, treemap, partition, pack), force simulation, chord,
  contours, Delaunay triangulation and geographic projections.
- **Guides and interaction**: axes, transitions, zoom, brush, drag.

**Why D3 felt declarative in an odd way.** Three things combine:

1. The data join is declarative in intent ("these elements correspond to this data, matched
   by key"), but you write it as an imperative chain of method calls on selections.
2. Enter, update and exit are incremental view maintenance written by hand. The programmer
   writes the insert handler, the change handler and the delete handler for every chart.
3. There is no chart object. The level of abstraction is the SVG attribute: you map data to
   glyphs through calls like `.attr("x", d => x(d.date))`, one attribute at a time.

Takeaway for Garo: point 2 is what Garo's maintained views already compute (spec §10,
§6.10). §6.3 says how.

### 3.7 Observable Plot (2021)

The D3 authors' own grammar, closer to ggplot2. A plot is a list of marks, each with
channels, plus transforms. Marks include `area`, `arrow`, `bar`, `box`, `cell`, `contour`,
`density`, `dot`, `frame`, `geo`, `hexgrid`, `image`, `line`, `link`, `rect`, `rule`,
`text`, `tick`, `tree`, `vector` and `waffle`. Transforms include `bin`, `group`, `stack`,
`dodge`, `normalize`, `window`, `hexbin`, `select`, `filter`, `sort` and `tree`.

Takeaway: `tree` is both a mark and a transform. Plot treats a layout as a transform that
adds position channels, which is the bridge from charts to diagrams.

### 3.8 Polaris and Tableau's VizQL (Stolte, Tang & Hanrahan, 2002)

Tableau's engine. Fields placed on the "rows" and "columns" shelves form an expression in a
**table algebra** with three operators: concatenation (`+`), cross (`×`) and nest (`/`).
The expression determines the grid of panes. A separate "marks" card assigns fields to
color, size, shape and label.

Takeaway: a second, independent invention of Wilkinson's algebra. A grid of small multiples
falls out of `region × year` with no special syntax.

### 3.9 Munzner, *Visualization Analysis and Design* (2014)

The framework that unifies charts and diagrams. Marks are points, lines and areas, and for
relations two more kinds: **connection** (a link between items) and **containment** (one
item drawn inside another). Channels split into two kinds:

- **Magnitude channels** show how much: position on a common scale, position on unaligned
  scales, length, tilt or angle, area, depth, color lightness, color saturation, curvature
  and volume.
- **Identity channels** show what kind: spatial region, color hue, motion and shape.

Munzner's design choices for an idiom: how to **encode** (arrange space, then map the other
channels), how to **manipulate** (interaction), how to **facet** (juxtapose side by side,
partition into regions, or superimpose in layers) and how to **reduce** (filter, aggregate,
embed). Spatial arrangements are rectilinear, parallel (parallel coordinates) or radial.
Networks are arranged as node-link diagrams, adjacency matrices or enclosure (nesting).

Takeaway: a flowchart and a bar chart share one alphabet. The flowchart uses connection and
containment marks and needs a layout; the bar chart uses area marks and needs only scales.

### 3.10 Mermaid

Mermaid is a family of separate diagram languages, about two dozen, several still marked
beta: flowchart, sequence, class, state, entity-relationship, user journey, Gantt, pie,
quadrant, requirement, git graph, C4, mind map, timeline, Sankey, XY chart, block, packet,
kanban, architecture, radar and treemap. Each type has its own syntax and its own layout.
Its one numeric chart, `xychart-beta`, draws only bars and lines.

Takeaway: Mermaid is the opposite of a grammar. It enumerates diagram types instead of
composing them. It is a useful **target** for the subset it covers, not a model to copy.

### 3.11 Graphviz and D2: graphs plus a layout engine

Graphviz's DOT language describes nodes, edges, attributes (shape, label, color, style,
arrowhead), subgraphs and clusters, and layout constraints such as `rank=same`. Separate
engines lay the graph out: `dot` (layered, for directed graphs), `neato` and `fdp` (force),
`circo` (circular), `twopi` (radial). D2 has the same split: shapes, connections and
containers in the language, and pluggable layout engines (dagre, ELK, TALA).

Takeaway: for diagrams, the description and the layout are separate concerns. The
description names the structure and the constraints, and a layout engine computes
positions.

## 4. The inventory

### 4.1 Marks

| Mark | Geometry | Used for | Names in other systems |
| --- | --- | --- | --- |
| point | a symbol at (x, y) | scatter, dot plot, map symbols | Vega-Lite `point`/`circle`/`square`; Plot `dot`; ggplot `geom_point` |
| rule | a straight segment between two positions | whiskers, reference lines, lollipop stems | Vega-Lite `rule`; Plot `rule`; Wilkinson `edge` |
| tick | a short segment at one position | medians, strip plots | Vega-Lite `tick`; Plot `tick` |
| line | a path through ordered points | time series, slope chart | Vega-Lite `line`/`trail`; Wilkinson `line`/`path` |
| area | the region between a line and a baseline | area chart, stream graph, density, error band | Vega-Lite `area`; Wilkinson `area` |
| rect | a box between (x, x2) and (y, y2) | bars, heatmap cells, Gantt bars, treemap tiles | Vega-Lite `bar`/`rect`; Wilkinson `interval`; Plot `bar`/`cell`/`rect` |
| arc | a slice between two angles and two radii | pie, donut, sunburst, radial bars | Vega-Lite `arc`; D3 `arc` |
| polygon | a closed region with given vertices | maps, Voronoi cells, contours | Vega-Lite `geoshape`; Wilkinson `polygon`/`contour` |
| text | a label at a position | annotations, labels, tables | Vega-Lite `text`; Plot `text` |
| image | a picture or icon at a position | icons in architecture diagrams, glyph charts | Vega-Lite `image`; Plot `image` |
| link | a connection between two items | graph edges, sankey ribbons, tree branches | Plot `link`/`arrow`; DOT edge; Munzner connection |
| shape | a node with a named outline (box, diamond, cylinder, …) | flowcharts, ER and class diagrams | DOT node `shape`; Mermaid node shapes; D2 shapes |
| group | a container that holds other marks | clusters, swimlanes, subgraphs, panels | DOT `subgraph cluster`; D2 containers; Munzner containment |

The first ten are chart marks. The last three are diagram marks. Everything in §5 is built
from these thirteen.

### 4.2 Channels

| Channel | Kind | Notes |
| --- | --- | --- |
| x, y | magnitude and identity | the strongest channels for both quantities and categories |
| x2, y2 | magnitude | the second end of a rect, rule, area or interval |
| offset (xOffset, yOffset) | identity | places siblings within one category band: grouped bars |
| theta, radius (and theta2, radius2) | magnitude | position in polar coordinates: pie, radar, sunburst |
| longitude, latitude | magnitude | position through a map projection |
| length | magnitude | usually implied by x2 − x or y2 − y |
| size | magnitude | the area of a point; weaker than length |
| angle | magnitude | rotation of a symbol or text; also slope |
| color lightness, saturation | magnitude | sequential and diverging color scales |
| color hue | identity | categorical color scales |
| opacity | magnitude | weak; mostly used for emphasis or overlap |
| shape | identity | point symbols, node outlines |
| stroke width, stroke dash | magnitude, identity | line weight; solid versus dashed series |
| texture | identity | rarely used on screen |
| text | — | the label itself |
| order | — | drawing order, and the order of points along a line |
| detail (series) | — | splits marks into series without a visible channel |
| row, column, facet | identity | which small multiple an item belongs to |
| tooltip, href | — | interaction only |

### 4.3 Scales

- **Continuous**: linear, log, power and square root, time.
- **Discrete positions**: band (a slot per category with a width, for bars) and point (a
  position per category, for dots).
- **Binning**: quantize (equal-width bins), quantile (equal-count bins), threshold (given
  cut points).
- **Color**: categorical, sequential (one hue, light to dark) and diverging (two hues around
  a midpoint).
- **Properties**: domain, range, whether it includes zero, whether it is reversed, "nice"
  rounding of the ends.

### 4.4 Coordinate systems

Cartesian; flipped Cartesian (the axes swapped, for horizontal bars); polar (pie, radar,
sunburst); geographic projections; parallel coordinates (one vertical axis per field).

### 4.5 Position adjustments

| Adjustment | What it does | Example |
| --- | --- | --- |
| identity | nothing | plain bars, scatter |
| stack | each mark starts where the previous one in its group ended | stacked bars, stacked area |
| normalize (fill) | stack, then scale each group to 100% | 100% stacked bars |
| center | stack around a middle baseline | stream graph |
| dodge | siblings side by side within one category | grouped (sibling) bars, beeswarm |
| jitter | small random offsets | strip plots with many overlapping points |

### 4.6 Data transforms (the "stat" layer)

Binning, aggregation (count, sum, mean, median, quantiles), windowed and cumulative
aggregates, filtering, sorting, lookup (joining another table), folding columns into rows
and pivoting rows into columns, density estimation, regression and loess smoothing, missing
value imputation and time unit truncation. §6.1 maps these to Garo.

### 4.7 Layouts

Positions that the data does not supply and no scale can compute:

| Family | Layouts |
| --- | --- |
| hierarchy | tidy tree, dendrogram (cluster), radial tree, treemap, partition (icicle, sunburst), circle packing |
| network | layered (Sugiyama: Graphviz `dot`, dagre, ELK), force-directed, circular, orthogonal routing |
| flow | Sankey, chord, alluvial, arc diagram |
| space filling | waffle grid, hexbin, Voronoi |
| geography | map projections and choropleth regions |
| sequence | lanes along time: sequence diagrams, git graphs, Gantt rows |

### 4.8 Composition

| Operation | Vega-Lite | Wilkinson / Polaris | Munzner |
| --- | --- | --- | --- |
| draw views on top of each other | `layer` | blend (`+`) | superimpose |
| place views side by side | `concat`, `hconcat`, `vconcat` | concatenation (`+` on shelves) | juxtapose |
| one view per group | `facet`, `row`, `column` | cross (`×`), nest (`/`) | partition |
| one view per field | `repeat` | — | juxtapose |

### 4.9 Guides

Axes (with ticks, tick labels and an axis title), legends (one per non-position channel),
gridlines, the chart title and subtitle, annotations (text, arrows, reference rules and
bands) and data labels on marks.

### 4.10 Diagram vocabulary

- **Nodes**: an outline shape (box, rounded box, circle, diamond, cylinder, …), a label, and
  sometimes compartments (a class's fields and methods, an ER entity's columns).
- **Edges**: direction, arrowheads at each end, a line style (solid, dashed, dotted, thick),
  a label, routing (straight, curved, orthogonal), and end markers such as ER cardinality.
- **Containers**: clusters, subgraphs, swimlanes and system boundaries.
- **Ports**: named attachment points on a node.
- **Constraints**: same rank, left-to-right order, alignment, direction of flow.
- **Sequence lanes**: lifelines, messages ordered in time, activation bars.

### 4.11 Interaction (out of scope for a first version)

Tooltips, hover highlighting, selection by click or by brushing a region, zoom and pan,
linked views where a selection in one filters another, and controls bound to parameters.

## 5. Idioms rebuilt from the alphabet

Each common chart or diagram type is a composition. The groups follow the Financial Times'
"Visual Vocabulary" categories, extended with diagrams.

### 5.1 Magnitude and ranking

| Idiom | Composition |
| --- | --- |
| bar | rect; x = category (band scale), y = value, y2 = 0 |
| horizontal bar | bar in flipped coordinates |
| sibling (grouped) bars | bar + dodge by series (offset = series, color = series) |
| stacked bars | bar + stack by series |
| 100% stacked bars | bar + normalize by series |
| lollipop | layer(rule from 0 to value, point at value) |
| Cleveland dot plot | point; y = category, x = value |
| bullet chart | layer(rect for ranges, rect for value, tick for target) |
| radar | line closed in polar coordinates; theta = category, radius = value |
| bump chart | line; x = time, y = rank (a rank is a grade) |

### 5.2 Change over time

| Idiom | Composition |
| --- | --- |
| line | line; x = time, y = value |
| multi-series line | line; detail or color = series |
| area, stacked area | area; + stack for stacked |
| stream graph | area + center |
| step line | line with step interpolation |
| slope chart | line with two x positions per series |
| sparkline | line with no guides |
| bar + line combo | layer(bar, line) sharing x; often independent y scales |
| candlestick | layer(rule from low to high, rect from open to close); color = up or down |
| waterfall | rect; y = running total after, y2 = running total before (a scan) |

### 5.3 Distribution

| Idiom | Composition |
| --- | --- |
| histogram | bin + count + rect with no gap between bins |
| density | density transform + area |
| box plot | quantiles per group + layer(rule for whiskers, rect for the middle half, tick for the median, point for outliers) |
| violin | density per group + area mirrored about the group's center |
| strip plot, beeswarm | point + jitter, or point + dodge |
| ECDF | sort + cumulative count + step line |
| error bars, error band | layer(point or line, rule or area from low to high) |

### 5.4 Correlation

| Idiom | Composition |
| --- | --- |
| scatter | point; x and y quantitative |
| bubble | scatter + size |
| connected scatter | layer(line ordered by time, point) |
| scatter with trend | layer(point, line from a regression transform) |
| heatmap | rect; x and y bands, color = value |
| scatter-plot matrix | repeat scatter over every pair of fields |
| quadrant chart | layer(scatter, two rules at the midpoints, text in each region) |

### 5.5 Part to whole

| Idiom | Composition |
| --- | --- |
| pie, donut | arc + stack in polar coordinates; donut sets an inner radius |
| waffle | count + square marks on a grid layout |
| treemap | hierarchy + treemap layout + rect |
| sunburst, icicle | hierarchy + partition layout + arc or rect |
| Marimekko | rect; widths from one share, stacked heights from another |

### 5.6 Flow

| Idiom | Composition |
| --- | --- |
| Sankey | nodes and weighted links + Sankey layout + rect nodes + ribbon links |
| chord | weighted matrix + chord layout + arcs and ribbons |
| arc diagram | nodes on one axis + curved links |

### 5.7 Hierarchy and network

| Idiom | Composition |
| --- | --- |
| tree, org chart | hierarchy + tidy tree layout + shape nodes + links |
| mind map | hierarchy + radial tree layout |
| flowchart | shape nodes + directed links + layered layout |
| state diagram | flowchart with state shapes and labeled transitions |
| class, ER diagram | shape nodes with compartments + links with end markers |
| architecture | groups for boundaries + image or shape nodes + links |
| adjacency matrix | heatmap over node pairs, rows ordered by a grade |

### 5.8 Time and process

| Idiom | Composition |
| --- | --- |
| Gantt | rect; x = start, x2 = end, y = task; optional links for dependencies |
| timeline | layer(rule for the axis, point at each event, text) |
| sequence diagram | lanes (rules) per participant + arrows ordered down the page + activation rects |
| git graph | lanes per branch + points per commit + links for merges |
| kanban | groups as columns + text cards in a grid layout |

### 5.9 Spatial

Choropleth (polygon + projection + color); symbol map (point at longitude and latitude +
size); flow map (links between locations).

### 5.10 What the rebuild shows

- **Thirteen marks are enough.** Every idiom above uses only the marks in §4.1.
- **Most idioms are one mark plus encodings.** Composite idioms (box plot, candlestick,
  lollipop, combo charts) are layers of two to four marks.
- **Chart types differ mainly in transforms and position adjustments**, not in marks. A
  histogram is a bar chart after binning. A waterfall is a bar chart after a scan.
- **Charts and diagrams split on layout.** Every chart's positions come from scales and
  position adjustments, which are computable directly from data. Every diagram needs a
  layout algorithm (§4.7) to place nodes.

## 6. How the inventory meets Garo as it stands

These are observations: what the inventory looks like next to the Garo that exists today.
The design built on them is spec §10A.

### 6.1 Most data transforms are already Garo operations

The reactive layer added no operators: the whole lattice lifts into maintained declarations
unchanged (spec §10.1). The transforms that chart libraries carry map onto existing Garo
operators in the same way:

| Vega-Lite transform | Garo |
| --- | --- |
| aggregate, joinaggregate | reduce (ㄷ) with the keyed (ㅐ) or grouped (ㅔ) vowel |
| bin | group (ㅊ) by buckets |
| window | local (ㅎ) and scan (ㄹ) |
| stack | a running total within each group: a grouped scan (ㄹ + ㅔ) |
| filter | select (ㄴ) |
| lookup | combine (ㅈ) and ref (ㅇ) |
| fold, pivot | shape (ㅁ) |
| sort, rank | order (ㅅ) and its grade |
| impute | the absence-aware final ㅍ: fill (깊, gip) |
| quantile, density, regression, loess | missing: the statistics gap in the Design queue's TODO list, item 3 |
| sample, jitter | need randomness, which enters only through ground tables (D51.3) |

What remains once these are taken out is marks, channels, scales, coordinates, adjustments,
composition and guides.

### 6.2 Position adjustments are Garo operations

Stack is a grouped scan: each mark's y2 is the running total before it and its y the
running total after it. Normalize is the balanced final ㅇ applied per group. Dodge is each
item's position within its group, which the ㅈ (position) final already computes. So the
finals ㄷ, ㅇ and ㅈ already carry the meanings of stack, normalize and dodge.

### 6.3 Maintained views replace D3's data join

A chart declared over a signal changes when its inputs change. Garo's delta laws (spec
§6.10) say which rows were inserted, changed and removed. That is D3's enter, update and exit,
computed instead of hand-written. Vega's view API accepts exactly such changesets (inserted
and removed rows), so a live chart can stream deltas to the renderer.

### 6.4 The targets disagree about who lays out

| Target | Lays out itself? | Takes | Coverage |
| --- | --- | --- | --- |
| Vega-Lite | yes | a semantic spec | charts, nearly complete |
| Mermaid | yes | per-type text | the diagram types it has; bar, line and pie only for charts |
| Graphviz, D2, ELK | yes | nodes, edges, constraints | diagrams |
| SVG, canvas, PNG | no | positioned shapes | everything, once positioned |
| terminal (ASCII, Unicode block and braille characters) | no | positioned shapes at low resolution | charts; simple diagrams |

Three facts follow from the table and the inventory:

- The targets that lay out take a semantic description: marks, encodings and scales, or
  nodes, edges and a layout name. The targets that do not lay out take positioned shapes.
- Once scales and adjustments are applied, a chart is a list of positioned marks. That list
  has the shape of a table: one row per mark, one column per channel (`mark`, `x`, `x2`,
  `y`, `y2`, `fill`, `text`, …).
- A chart's positions come from scales and adjustments, computed from the data. A diagram's
  need a layout algorithm, and layered and force layouts are not array-shaped.

## Sources

- Jacques Bertin, *Semiology of Graphics* (1967; English translation 1983).
- William S. Cleveland and Robert McGill, "Graphical Perception" (1984).
- Jock Mackinlay, "Automating the Design of Graphical Presentations of Relational
  Information" (1986).
- Leland Wilkinson, *The Grammar of Graphics* (1999; 2nd ed. 2005).
- Hadley Wickham, "A Layered Grammar of Graphics" (2010).
- Chris Stolte, Diane Tang and Pat Hanrahan, "Polaris: A System for Query, Analysis, and
  Visualization of Multidimensional Relational Databases" (2002).
- Tamara Munzner, *Visualization Analysis and Design* (2014).
- Arvind Satyanarayan et al., "Vega-Lite: A Grammar of Interactive Graphics" (2017).
- Michael Bostock, Vadim Ogievetsky and Jeffrey Heer, "D3: Data-Driven Documents" (2011).
- Financial Times, "Visual Vocabulary".
- [Vega-Lite bar mark, including grouped bars with `xOffset`](https://vega.github.io/vega-lite/docs/bar.html)
- [Vega-Lite streaming data tutorial](https://vega.github.io/vega-lite/tutorials/streaming.html)
- [Vega view API](https://vega.github.io/vega/docs/api/view)
- [Observable Plot transforms](https://observablehq.com/@observablehq/plot-transforms)
- [Mermaid XY chart syntax](https://mermaid.js.org/syntax/xyChart.html)
- [draw.io: supported Mermaid diagram types](https://www.drawio.com/docs/manual/mermaid/mermaid-supported-diagram-types/)
