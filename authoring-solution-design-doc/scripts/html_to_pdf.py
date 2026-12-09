#!/usr/bin/env python3
"""Render a self-contained SDD HTML file to PDF with headless Chromium.

Usage:
    python html_to_pdf.py input.html [output.pdf] [--a4] [--landscape]

Tries, in order: the Edge channel, the Chrome channel, bundled Chromium.
Page size comes from the HTML's own @page rule unless --a4 is passed.
Background graphics are always on (the cover gradient and table tints need it).
Headers and footers are off. Prints the page count when pypdf is installed.

Setup (once):
    pip install playwright pypdf
    playwright install chromium        # only needed if Edge/Chrome are not installed
On Windows the launcher may be `py -3` instead of `python`.
"""
import argparse
import pathlib
import sys

from playwright.sync_api import sync_playwright


def launch(p):
    last = None
    for kwargs in ({"channel": "msedge"}, {"channel": "chrome"}, {}):
        try:
            return p.chromium.launch(**kwargs)
        except Exception as e:  # browser not installed under that channel
            last = e
    raise SystemExit(f"No Chromium-based browser could be launched: {last}")


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("html")
    ap.add_argument("pdf", nargs="?")
    ap.add_argument("--a4", action="store_true", help="force A4 (EMEA); default follows the @page rule")
    ap.add_argument("--landscape", action="store_true")
    args = ap.parse_args()

    src = pathlib.Path(args.html).resolve()
    if not src.exists():
        raise SystemExit(f"Input not found: {src}")
    out = pathlib.Path(args.pdf).resolve() if args.pdf else src.with_suffix(".pdf")

    with sync_playwright() as p:
        browser = launch(p)
        page = browser.new_page()
        page.goto(src.as_uri(), wait_until="load")
        page.emulate_media(media="print")
        opts = dict(
            path=str(out),
            print_background=True,
            prefer_css_page_size=not args.a4,
            display_header_footer=False,
            landscape=args.landscape,
        )
        if args.a4:
            opts["format"] = "A4"
            opts["margin"] = {"top": "0.7in", "right": "0.65in", "bottom": "0.75in", "left": "0.65in"}
        page.pdf(**opts)
        browser.close()

    size_kb = out.stat().st_size / 1024
    pages = "?"
    try:
        from pypdf import PdfReader

        pages = len(PdfReader(str(out)).pages)
    except Exception:
        pass
    print(f"Wrote {out}  ({size_kb:.0f} KB, {pages} pages)")
    if isinstance(pages, int) and not (15 <= pages <= 25):
        print("Note: the guide targets 15-25 pages for a full SDD; a short sample is fine.", file=sys.stderr)


if __name__ == "__main__":
    main()
