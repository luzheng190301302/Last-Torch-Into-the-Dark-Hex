from pathlib import Path
import sys

from pypdf import PdfReader


def main() -> int:
    if len(sys.argv) < 4:
        print("usage: extract_pdf_pages.py <pdf_path> <output_dir> <page1> [<page2> ...]")
        return 1

    pdf_path = Path(sys.argv[1])
    output_dir = Path(sys.argv[2])
    pages = [int(arg) for arg in sys.argv[3:]]

    reader = PdfReader(str(pdf_path))
    output_dir.mkdir(parents=True, exist_ok=True)

    for page_num in pages:
        text = reader.pages[page_num - 1].extract_text() or ""
        out_path = output_dir / f"page_{page_num}.txt"
        out_path.write_text(text, encoding="utf-8")
        print(f"wrote {out_path}")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
