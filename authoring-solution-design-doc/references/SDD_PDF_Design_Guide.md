# Solution Design Document — PDF Design Guide

A reusable style and structure guide for producing delivery-grade Solution Design Documents (SDDs).

The document is authored as a single self-contained HTML file (inline `<style>`, inline SVG diagrams, no external assets). We want to create a PDF of the document as well.

---

## 1. Design principles

| Principle | What it means in practice |
|---|---|
| **Blueprint, not brochure** | Every page should help a delivery team build something. Prefer tables, inventories and diagrams over prose. |
| **Evidence-based** | Facts (counts, field names, coverage) come from the real environment. Label anything estimated as *indicative*. |
| **Scannable** | Short paragraphs (2–4 sentences), clear H2/H3 hierarchy, one idea per table row. |
| **Calm and corporate** | Navy/blue palette, lots of white space, colour used only for meaning (status, severity, emphasis). |
| **Self-contained** | One HTML file, no web fonts or CDNs, so it renders identically offline and in print. |

---

## 2. Page setup

| Property | Value |
|---|---|
| Paper | US Letter (`@page { size: Letter; }`); use A4 for EMEA audiences |
| Margins | Top 0.7in · Right 0.65in · Bottom 0.75in · Left 0.65in |
| Usable width | ≈ 700px. Size all diagrams to `width="700"` |
| Headers/footers | None (print with the browser's header/footer option turned off) |
| Page breaks | `.pb { page-break-before: always; }` on major H2 sections; `page-break-inside: avoid` on rows, callouts and figures; `page-break-after: avoid` on headings |

```css
@page { size: Letter; margin: 0.7in 0.65in 0.75in 0.65in; }
* { box-sizing: border-box; }
```

---

## 3. Colour palette

| Token | Hex | Usage |
|---|---|---|
| **Navy** | `#001E5B` | Headings, entity headers, dark bars, table header text |
| **Primary Blue** | `#0176D3` | H2 underline, table header border, links/codes, custom-object outlines, KPI values |
| **Royal Blue** | `#022AC0` | Cover gradient mid-stop, inline code colour |
| **Electric Blue** | `#066AFE` | Cover gradient end-stop |
| **Page Tint** | `#EEF5FD` | Table header fill, info callouts, diagram layer bands |
| **Layer Tint 2** | `#F4F7FB` | Alternate diagram band |
| **Ink** | `#181818` | Body text |
| **Muted** | `#5C5C5C` | Captions, footnotes, secondary diagram text, arrows |
| **Line** | `#E5E5E5` | Table row dividers, card borders |
| **Success** | `#06A59A` (text `#047a72`) | "Low" severity / optional pills |
| **Warning** | `#DA9F01` (text `#8a6500`, fill `#FFF8E6`) | "Medium" pills, warning callouts |
| **Danger** | `#B60554` (fill `#FCEEF3`) | "High" pills, risk callouts. Never use as a solid block |

**Rules**
- Red/danger is only ever a *tint* (10% fill with coloured text), never a solid background.
- At most one accent colour per element. Blue means structure; amber and magenta mean status.

---

## 4. Typography

| Element | Spec |
|---|---|
| Font stack | `"Helvetica Neue", Arial, sans-serif` (system fonts only) |
| Body | 10.5pt, line-height 1.45, colour Ink |
| H1 (cover only) | 26pt, weight 600, white |
| H2 (section) | 16pt, weight 600, Navy, 2px Primary Blue bottom border, 26px top margin |
| H3 (sub-section) | 12.5pt, weight 600, Navy |
| H4 (minor) | 11pt, weight 600, Navy |
| Tables | 9pt |
| Captions / footnotes | 8.5pt, Muted |
| Code / API names | `Menlo, Consolas, monospace`, 8.4pt, Royal Blue |
| Letter-spacing | `-0.01em` on headings; `0.12em` uppercase for the cover eyebrow |

**Naming convention:** API names (objects, fields, classes, components) always go in `<code>`. Business terms stay in plain text.

---

## 5. Components

### 5.1 Cover block
- Rounded panel (`border-radius: 14px`), padding `64px 48px 48px`.
- Background `linear-gradient(135deg, #001E5B, #022AC0 55%, #066AFE)`, white text.
- Content order: uppercase eyebrow ("SOLUTION DESIGN DOCUMENT") → H1 title on two lines → one-line subtitle (13pt) → metadata table (source environment, analysis window, date, version, prepared by) with translucent white row dividers.

### 5.2 KPI strip
- A flex row of 4–6 equal cards directly below the cover.
- Card: white, 1px Line border, 10px radius, soft shadow `0 2px 10px rgba(0,30,91,.06)`.
- Value 18pt Primary Blue, weight 600; label 8.5pt Muted.
- Use for headline inventory counts (objects, fields, components, classes, actions).

### 5.3 Contents
- Two-column list (`columns: 2`), 10pt, numbered sections plus lettered appendices. No page numbers.

### 5.4 Tables (the workhorse)
- Full width, collapsed borders, 9pt.
- Header: Page Tint fill, Navy text, 1.5px Primary Blue bottom border.
- Rows: 1px Line divider, `vertical-align: top`, `page-break-inside: avoid`.
- Fix the first column width (`style="width:22–30%"`) so long rationale columns wrap cleanly.
- Standard table shapes:
  - **Inventory:** Component · Function · Data source
  - **Decision:** Decision · Rationale
  - **Risk:** # · Finding · Severity pill · Recommendation
  - **Dependency:** # · Prerequisite · Why · Reversible?
  - **Licensing:** Capability · Candidate SKU(s) · Who needs it

### 5.5 Status pills
```html
<span class="pill p-high">Required</span>
<span class="pill p-med">Optional channel</span>
<span class="pill p-low">Future</span>
```
- Inline-block, `padding: 1px 7px`, `border-radius: 10px`, 8pt bold.
- High = Danger tint, Medium = Warning tint, Low = Success tint.
- Keep pill text to one or two words ("Required", "Compile dependency", "Easiest", "No").

### 5.6 Callouts
| Variant | Class | Border / fill | Use for |
|---|---|---|---|
| Info | `.callout` | Primary Blue / Page Tint | Design intent, build notes |
| Warning | `.callout.warn` | Warning / `#FFF8E6` | Gaps, "indicative only" disclaimers |
| Risk | `.callout.risk` | Danger / `#FCEEF3` | Quality gates and blockers |

- 4px left border, 6px radius, `padding: 8px 12px`.
- Open with a bold lead-in ("**Note:**", "**Quality gate:**", "**Design intent.**").
- Use one or two callouts per section at most.

### 5.7 Figures and captions
- Wrap each SVG in `.fig` (centred, no page breaks inside).
- Follow it with `.cap`: 8.5pt Muted, centred, in the form "Figure N — what it shows".

---

## 6. Diagram conventions (inline SVG)

All diagrams are hand-built SVG, 700px wide, using the same font stack at 9.5–10px.

### 6.1 Architecture (layered)
- Three horizontal **layer bands** (rounded 10px, tint fills): EXPERIENCE → SERVICE / AI LAYER → DATA LAYER, each with a bold uppercase Navy label at top-left.
- Boxes: white fill, 8px radius. Experience boxes have a Primary Blue stroke; service boxes a Navy stroke.
- Box title in bold coloured text, then 3–5 lines of detail in Ink, with a muted footnote line where needed.
- Shared service layers render as a **solid Navy bar** with white bold text.
- Planned or future elements use a **dashed Primary Blue** outline (`stroke-dasharray="4 3"`).
- Arrows: Muted grey lines with a filled triangle marker, flowing top-down.

### 6.2 Entity relationship diagram
- Standard objects: white box, Navy 1.2px stroke, Navy bold title.
- New custom objects: white box, Primary Blue 1.6px stroke, Primary Blue bold title.
- List 4–6 key fields per entity (`·`-separated pairs). End with "(+N more)" where fields are truncated.
- Relationship lines are Primary Blue, with a **crow's-foot marker on the "many" side**, and are labelled in 8.5px Muted text with the field name and type (e.g. "Account__c (Lookup, SetNull)").
- Place the hub entity (e.g. Account) in the centre, with custom objects above and standard transactional objects below.
- Caption the legend: "blue = new custom objects; arrow head = 'many' side".

### 6.3 Dependency graph
- Top row: consumer components (small 86×24 boxes, Primary Blue stroke).
- Middle: the service they depend on (solid Navy bar), with shared libraries and "no dependency" groups in tinted side boxes.
- Bottom: the data objects consumed.
- Arrows are Primary Blue with filled markers, converging on the service.

---

## 7. Document structure (section template)

| # | Section | Must contain |
|---|---|---|
| Cover | Title, subtitle, metadata table, KPI strip, contents | — |
| 1 | Executive summary | 2–3 paragraphs + a "Design intent" callout |
| 2 | Scope & assumptions | In scope / out of scope table; assumptions list |
| 3 | Salesforce products used | Product · usage · required pill |
| 4 | Solution architecture | Layered diagram + key design decisions table |
| 5 | Data model & relationships | ERD, custom object table, picklists, standard-object extensions, data volumes |
| 6 | Component catalogue | UI components, server classes, other metadata |
| 7 | AI / integration channels | Agent topics → actions → code; channel set-up table with difficulty pills |
| 8 | Security & access model | Control · current design · production recommendation |
| 9 | Dependencies | Prerequisites table (with reversibility) + dependency graph |
| 10 | Build & deployment plan | Deployment waves, data-load order, delivery epics with effort |
| 11 | Test strategy & quality gates | Coverage table + risk callout + test approach |
| 12 | Licensing (indicative) | Warning callout disclaimer + SKU mapping table |
| 13 | Risks, open questions & recommendations | Severity-ranked risk table + business questions |
| App. A | Metadata inventory | Type · members |
| App. B | Field dictionary | Object · field · type |

Start a new page (`class="pb"`) at sections 1, 4, 5, 6, 7, 9, 11, 13 and each appendix, or wherever a large diagram would otherwise split.

---

## 8. Writing style

- **Voice:** neutral and advisory. Use hedged language for findings ("appears", "may", "recommend validating").
- **Recommendations:** imperative and specific ("Add `WITH USER_MODE` to all SOQL"), not vague ("improve security").
- **Numbers:** always include counts and units (e.g. "1,440 records", "≈15 queries", "≥75% coverage").
- **Disclaimers:** put licensing, effort estimates and point-in-time data in Warning callouts or Muted footnotes.
- **Never include** secrets, consumer keys, passwords or user-identifying data from the source environment.
- Close the document with a Muted footnote stating the source and the analysis date.

---

## 9. Producing the PDF

1. Author a single HTML file containing `<!DOCTYPE html>`, an inline `<style>` block (Sections 2–5) and inline SVG diagrams.
2. Open it in Chrome or Edge, choose **Print → Save as PDF**, and set **Margins: Default**, **Headers and footers: off** and **Background graphics: on**. A headless Chromium print gives identical results for automation.
3. Review page breaks: no orphaned headings, no table rows or diagrams split across pages, and SVG text not clipped (shorten labels rather than shrinking the font below 8.5px).
4. The target length for a mid-sized solution is 15–25 pages.

---

## 10. Reusable CSS (drop-in)

```css
body { font-family: "Helvetica Neue", Arial, sans-serif; color:#181818; font-size:10.5pt; line-height:1.45; margin:0; }
h1,h2,h3,h4 { color:#001E5B; font-weight:600; letter-spacing:-0.01em; }
h1 { font-size:26pt; margin:0 0 6px; color:#fff; }
h2 { font-size:16pt; border-bottom:2px solid #0176D3; padding-bottom:4px; margin:26px 0 10px; page-break-after:avoid; }
h3 { font-size:12.5pt; margin:18px 0 6px; page-break-after:avoid; }
h4 { font-size:11pt; margin:12px 0 4px; }
table { width:100%; border-collapse:collapse; margin:8px 0 14px; font-size:9pt; }
tr { page-break-inside:avoid; }
th { background:#EEF5FD; color:#001E5B; text-align:left; padding:5px 6px; border-bottom:1.5px solid #0176D3; }
td { padding:4px 6px; border-bottom:1px solid #E5E5E5; vertical-align:top; }
code { font-family:Menlo,Consolas,monospace; font-size:8.4pt; color:#022AC0; }
.cover { background:linear-gradient(135deg,#001E5B,#022AC0 55%,#066AFE); color:#fff; padding:64px 48px 48px; border-radius:14px; margin-bottom:22px; }
.kpis { display:flex; gap:10px; margin:12px 0 18px; }
.kpi { flex:1; background:#fff; border:1px solid #E5E5E5; border-radius:10px; padding:10px 12px; box-shadow:0 2px 10px rgba(0,30,91,.06); }
.kpi .v { font-size:18pt; font-weight:600; color:#0176D3; } .kpi .l { font-size:8.5pt; color:#5C5C5C; }
.callout { border-left:4px solid #0176D3; background:#EEF5FD; padding:8px 12px; border-radius:6px; margin:10px 0; page-break-inside:avoid; }
.callout.warn { border-color:#DA9F01; background:#FFF8E6; } .callout.risk { border-color:#B60554; background:#FCEEF3; }
.pill { display:inline-block; padding:1px 7px; border-radius:10px; font-size:8pt; font-weight:600; }
.p-high { background:rgba(182,5,84,.1); color:#B60554; } .p-med { background:rgba(218,159,1,.15); color:#8a6500; } .p-low { background:rgba(6,165,154,.12); color:#047a72; }
.toc { columns:2; font-size:10pt; } .pb { page-break-before:always; }
.fig { text-align:center; margin:10px 0 4px; page-break-inside:avoid; } .cap { font-size:8.5pt; color:#5C5C5C; text-align:center; margin-bottom:14px; }
.small { font-size:8.5pt; color:#5C5C5C; }
```

---

*The companion HTML file in the same reference is a complete working example of every component above.*
