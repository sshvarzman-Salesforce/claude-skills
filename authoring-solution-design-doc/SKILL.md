---
name: authoring-solution-design-doc
description: "Write a delivery-grade Solution Design Document (SDD) as a single self-contained HTML file and render it to a polished PDF, following the SDD PDF Design Guide: Salesforce navy/blue palette, cover panel with metadata table, KPI strip, two-column contents, 13 standard sections plus Appendix A (metadata inventory) and B (field dictionary), status pills, callouts, and three hand-built inline-SVG diagrams (layered architecture, entity relationship diagram with crow's-foot, dependency graph). Ships the full design guide (references/), a working fill-in template with every component (assets/sdd-template.html) and a headless-Chromium HTML-to-PDF script (scripts/html_to_pdf.py). Use whenever someone asks for a solution design document, SDD, technical design document, delivery blueprint, architecture document or handover document for a Salesforce build or demo (Agentforce, Service Cloud, Data Cloud, Flow, LWC, Apex), or wants an existing build documented as a PDF, or wants the SDD style applied to a document. Trigger on: 'solution design document', 'SDD', 'design doc PDF', 'technical handoff PDF', 'blueprint for the delivery team', 'document this build as a PDF', 'architecture document with diagrams', 'SDD PDF design guide'."
compatibility: "Python 3.9+ with `playwright` (Edge, Chrome or bundled Chromium) for PDF output; `pypdf` optional for the page count; `pypdfium2` optional for page images. No network or web fonts needed. Works on Windows, macOS and Linux."
metadata:
  version: "1.0"
  last_updated: "2026-12-09"
  source: "SDD PDF Design Guide (DK)"
---

# Authoring a Solution Design Document (SDD)

## What this skill is for

Turn a real Salesforce build (an org, a repo, a demo) into a **delivery-grade Solution Design Document**: one self-contained HTML file, rendered to PDF, that a delivery team can build from. The look, structure and writing rules come from the **SDD PDF Design Guide (DK)**, which is bundled in full as `references/SDD_PDF_Design_Guide.md`.

Design principles, in short: **blueprint, not brochure** (tables, inventories and diagrams over prose), **evidence-based** (counts and names come from the real environment; estimates are labelled *indicative*), **scannable**, **calm and corporate** (colour only for meaning), **self-contained** (inline CSS and SVG, no web fonts or CDNs).

## What ships with this skill

| File | Purpose |
|---|---|
| `references/SDD_PDF_Design_Guide.md` | The full guide: page setup, palette, typography, components, diagram conventions, section template, writing style, drop-in CSS. Read the section you need, not the whole file. |
| `assets/sdd-template.html` | A complete, working SDD with placeholder text in `[square brackets]`: cover, KPI strip, contents, all 13 sections, Appendix A and B, three SVG diagrams, every component. **Copy it and fill it in; do not rebuild the CSS.** |
| `scripts/html_to_pdf.py` | Headless Chromium print to PDF (Letter or A4, background graphics on, headers and footers off), prints the page count. |
| `scripts/pdf_to_png.py` | Rasterizes each PDF page to PNG (via `pypdfium2`, no poppler needed) so the layout can be checked by eye. |
| `assets/sdd-template-preview.pdf` | The unfilled template rendered to PDF (11 pages), to see the target look before starting. |

## Workflow

1. **Establish the facts first.** An SDD is evidence-based, so collect real numbers before writing a word: object, field, class, component, flow, agent topic and action counts; record counts; deployed versions; permission sets; dependencies; test coverage. Source them from the repo (`force-app/`, `package.xml`, NOTES/README files), the org (`sf data query`, `sf project retrieve`, tooling API) or the user. If a fact cannot be verified, label it *indicative* or leave it as an open question; never invent it.
2. **Confirm the basics with the user only if missing:** solution name, customer or programme, audience (delivery team, customer architects, executives), paper size (Letter default, A4 for EMEA), and the date and source environment for the closing footnote.
3. **Copy the template** to the working folder (never edit the file inside the skill folder):
   ```bash
   cp ~/.claude/skills/authoring-solution-design-doc/assets/sdd-template.html ./<Solution>-SDD.html
   ```
   On Windows PowerShell: `Copy-Item "$HOME\.claude\skills\authoring-solution-design-doc\assets\sdd-template.html" .\<Solution>-SDD.html`.
4. **Fill it in section by section**, replacing every `[bracketed]` placeholder. Keep the CSS block exactly as shipped (it is the guide's drop-in CSS plus `.cover .eyebrow`, `.cover .sub`, `.cover table` helpers). Delete rows or sections that do not apply; add rows by copying an existing row.
5. **Redraw the three diagrams** from the real data (see *Diagrams* below). The template SVGs are structural examples with placeholder names; relabel, resize boxes, and add or remove entities to match the build.
6. **Render to PDF:**
   ```bash
   python ~/.claude/skills/authoring-solution-design-doc/scripts/html_to_pdf.py ./<Solution>-SDD.html          # Letter
   python ~/.claude/skills/authoring-solution-design-doc/scripts/html_to_pdf.py ./<Solution>-SDD.html --a4     # EMEA
   ```
   On Windows use `py -3` in place of `python`. First-time setup: `pip install playwright pypdf` (plus `playwright install chromium` if neither Edge nor Chrome is installed).
7. **Check the PDF visually** (see the QA checklist). Rasterize the pages and look at each one; fix and re-render until clean:
   ```bash
   pip install pypdfium2     # once
   python ~/.claude/skills/authoring-solution-design-doc/scripts/pdf_to_png.py ./<Solution>-SDD.pdf ./sdd_pages
   ```
   Then view `sdd_pages/p01.png`, `p02.png`, and so on with the Read tool (it shows images). Reading the PDF directly with the Read tool needs poppler (`pdftoppm`), which is often missing on Windows.
8. **Deliver:** give the user the HTML (editable source) and the PDF, with the page count and anything you could not verify.

## Structure (13 sections plus appendices)

Cover (title, subtitle, metadata table, KPI strip, contents) → 1 Executive summary → 2 Scope & assumptions → 3 Salesforce products used → 4 Solution architecture → 5 Data model & relationships → 6 Component catalogue → 7 AI / integration channels → 8 Security & access model → 9 Dependencies → 10 Build & deployment plan → 11 Test strategy & quality gates → 12 Licensing (indicative) → 13 Risks, open questions & recommendations → Appendix A Metadata inventory → Appendix B Field dictionary.

Start a new page (`class="pb"`) at sections 1, 4, 5, 6, 7, 9, 11, 13 and each appendix, or wherever a large diagram would otherwise split. Target **15–25 pages** for a mid-sized solution; a small build can drop sections that do not apply (say so in section 2 rather than leaving empty headings).

## Components cheat sheet

| Component | Markup | Rule |
|---|---|---|
| Status pill | `<span class="pill p-high">Required</span>` (`p-med`, `p-low`) | One or two words. High = danger tint, medium = warning tint, low = success tint. |
| Callout | `<div class="callout">`, `.callout.warn`, `.callout.risk` | Bold lead-in ("**Design intent.**", "**Note:**", "**Quality gate:**"). One or two per section at most. |
| Figure | `<div class="fig"><svg width="700" …></svg></div><div class="cap">Figure N — …</div>` | Always 700px wide; always captioned. |
| Table | `<table>` with first column width set (`style="width:22–30%"`) | Standard shapes: Inventory (Component · Function · Data source), Decision (Decision · Rationale), Risk (# · Finding · Severity · Recommendation), Dependency (# · Prerequisite · Why · Reversible?), Licensing (Capability · Candidate SKU(s) · Who needs it). |
| API names | `<code>Custom_Object__c</code>` | Objects, fields, classes, components and flows always in `<code>`; business terms stay plain. |

## Diagrams (hand-built inline SVG, 700px wide)

- **Layered architecture:** three bands (EXPERIENCE → SERVICE / AI LAYER → DATA LAYER). Experience boxes: Primary Blue stroke. Service boxes: Navy stroke. Shared service layer: **solid Navy bar** with white bold text. Planned or future elements: **dashed** Primary Blue outline (`stroke-dasharray="4 3"`). Arrows top-down, Muted grey, filled marker.
- **Entity relationship diagram:** standard objects Navy 1.2px, new custom objects Primary Blue 1.6px; 4–6 key fields per entity, ending "(+N more)"; hub entity (usually Account) in the centre, custom objects above, transactional objects below. Relationship lines Primary Blue with a **crow's-foot marker at the "many" end**, labelled with field name and type, for example `Account__c (Lookup, SetNull)`.
- **Dependency graph:** consumers on top (86×24 boxes), the shared service as a solid Navy bar in the middle, shared libraries and "no dependency" groups in tinted side boxes, data objects at the bottom; Primary Blue arrows converge on the service.
- Font size 9.5–10px in diagrams; never below **8.5px**. Shorten labels instead of shrinking the font.

## Writing style

- **Voice:** neutral and advisory; hedge findings ("appears", "may", "recommend validating").
- **Recommendations:** imperative and specific ("Add `WITH USER_MODE` to all SOQL"), never vague ("improve security").
- **Numbers:** always counts and units ("1,440 records", "≈15 queries", "≥75% coverage").
- **Disclaimers:** licensing, effort estimates and point-in-time data go in a Warning callout or a Muted footnote and are labelled *indicative*.
- **Paragraphs:** 2–4 sentences; one idea per table row.
- Close the document with the Muted footnote stating the **source and the analysis date**.

## Hard rules

- **Never include secrets or user data from the source environment:** no passwords, consumer keys or secrets, tokens, session ids, connection strings, or customer-identifying data (names with contact details, account or customer ids, emails, phone numbers, card or government ids). Use counts and generic names instead ("1,440 contact records", "Customer_1"). If the source material contains such data, tell the user in one line and leave it out of the document.
- **Danger red is a tint only** (10% fill with coloured text), never a solid block. At most one accent colour per element: blue means structure; amber and magenta mean status.
- **One self-contained HTML file:** inline `<style>`, inline SVG, system font stack, no CDNs, no web fonts, no external images. It must render identically offline and in print.
- **No headers or footers in the PDF** and **background graphics on** (the cover gradient and table tints depend on it); the script handles both.
- **Do not invent facts.** A placeholder that cannot be filled with a verified number or name is removed or turned into an open question in section 13.

## QA checklist (run before delivering)

- [ ] No `[bracketed]` placeholder text is left (search the HTML for `[`; legitimate `[` in code excepted).
- [ ] Page count is sensible (15–25 for a full SDD) and the cover is page 1 with the KPI strip and contents.
- [ ] No orphaned headings, no table rows or figures split across pages, no clipped SVG text.
- [ ] Every figure has a `.cap` caption numbered in order; every diagram name matches the tables.
- [ ] KPI strip numbers match the inventory tables and Appendix A.
- [ ] Risk table is severity-ranked with imperative recommendations; licensing and estimates are marked indicative.
- [ ] No secrets or personal data anywhere (search for `@`, `password`, `token`, `secret`, 15/18-character Salesforce ids).
- [ ] Closing footnote states the source environment and analysis date.

If the diagrams do not fit after a relabel, resize boxes rather than font sizes; if a page break splits something, add `class="pb"` before the section or wrap the block in an element with `page-break-inside:avoid`.

## Credit

The design guide in `references/` is the **SDD PDF Design Guide (DK)**. This skill packages it with a working template and a render script so it can be applied repeatably.
