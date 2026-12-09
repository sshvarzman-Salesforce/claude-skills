#!/usr/bin/env python3
"""Rasterize every page of a PDF to PNG so the layout can be checked by eye.

Usage:
    python pdf_to_png.py document.pdf [out_dir] [--scale 1.1]

Needs `pip install pypdfium2` (no poppler required). Writes p01.png, p02.png, ...
Open the PNGs (or read them with an image-capable viewer) and run the QA checklist in SKILL.md.
"""
import argparse
import pathlib

import pypdfium2 as pdfium


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("pdf")
    ap.add_argument("out_dir", nargs="?")
    ap.add_argument("--scale", type=float, default=1.1)
    args = ap.parse_args()

    src = pathlib.Path(args.pdf).resolve()
    out = pathlib.Path(args.out_dir).resolve() if args.out_dir else src.parent / (src.stem + "_pages")
    out.mkdir(parents=True, exist_ok=True)

    pdf = pdfium.PdfDocument(str(src))
    for i in range(len(pdf)):
        pdf[i].render(scale=args.scale).to_pil().save(out / f"p{i + 1:02d}.png")
    print(f"Wrote {len(pdf)} page images to {out}")


if __name__ == "__main__":
    main()
