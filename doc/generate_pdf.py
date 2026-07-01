"""
generate_datasheet_pdf.py
Generates a professional PDF from the eTan Trinity datasheet markdown.
Run: python generate_datasheet_pdf.py
Requires: pip install reportlab markdown
"""

import sys
import subprocess

# Auto-install dependencies
def install(pkg):
    subprocess.check_call([sys.executable, "-m", "pip", "install", pkg, "-q"])

try:
    from reportlab.lib.pagesizes import A4
except ImportError:
    print("Installing reportlab...")
    install("reportlab")
    from reportlab.lib.pagesizes import A4

try:
    import markdown
except ImportError:
    print("Installing markdown...")
    install("markdown")
    import markdown

from reportlab.platypus import (
    SimpleDocTemplate, Paragraph, Spacer, Table, TableStyle,
    HRFlowable, Preformatted, KeepTogether
)
from reportlab.lib.styles import getSampleStyleSheet, ParagraphStyle
from reportlab.lib.units import mm, cm
from reportlab.lib import colors
from reportlab.lib.enums import TA_LEFT, TA_CENTER, TA_RIGHT, TA_JUSTIFY
from reportlab.platypus import PageBreak
import re
import os

# ─── Brand colours ────────────────────────────────────────────────────────────
ETAN_NAVY    = colors.HexColor("#0D1B2A")   # deep navy header
ETAN_TEAL    = colors.HexColor("#1A7A8A")   # accent teal
ETAN_TEAL_L  = colors.HexColor("#D0EEF2")   # light teal (table header)
ETAN_GREY    = colors.HexColor("#F5F5F5")   # light grey (alt row)
ETAN_ORANGE  = colors.HexColor("#E07B39")   # warning orange
WHITE        = colors.white
BLACK        = colors.black

PAGE_W, PAGE_H = A4
MARGIN = 2.0 * cm

# ─── Style Sheet ──────────────────────────────────────────────────────────────
styles = getSampleStyleSheet()

def make_style(name, parent="Normal", **kwargs):
    s = ParagraphStyle(name, parent=styles[parent], **kwargs)
    styles.add(s)
    return s

# Cover / header styles
S_BRAND      = make_style("Brand",      fontSize=9,  textColor=ETAN_TEAL,  fontName="Helvetica-Bold", spaceBefore=2, spaceAfter=2)
S_TITLE      = make_style("DSTitle",    fontSize=22, textColor=ETAN_NAVY,  fontName="Helvetica-Bold", spaceAfter=4, leading=26)
S_SUBTITLE   = make_style("DSSubtitle", fontSize=13, textColor=ETAN_TEAL,  fontName="Helvetica-Bold", spaceAfter=2)
S_PARTNUM    = make_style("PartNum",    fontSize=10, textColor=colors.grey, fontName="Helvetica", spaceAfter=12)

# Body styles
S_H1         = make_style("DSH1",  fontSize=14, textColor=WHITE,      fontName="Helvetica-Bold",
                           backColor=ETAN_NAVY, spaceAfter=4, spaceBefore=14,
                           leftIndent=-MARGIN+2*mm, rightIndent=-MARGIN+2*mm,
                           borderPad=4, leading=18)
S_H2         = make_style("DSH2",  fontSize=11, textColor=ETAN_NAVY,  fontName="Helvetica-Bold",
                           spaceAfter=3, spaceBefore=10, leading=15,
                           borderPad=2)
S_H3         = make_style("DSH3",  fontSize=10, textColor=ETAN_TEAL,  fontName="Helvetica-Bold",
                           spaceAfter=2, spaceBefore=6, leading=13)
S_BODY       = make_style("DSBody", fontSize=9, fontName="Helvetica", leading=13,
                           spaceAfter=4, textColor=colors.HexColor("#1A1A1A"))
S_CODE       = make_style("DSCode", fontSize=8, fontName="Courier",
                           backColor=colors.HexColor("#F0F4F8"),
                           leftIndent=6, rightIndent=6, spaceAfter=6, spaceBefore=2,
                           leading=11, borderPad=4)
S_NOTE       = make_style("DSNote", fontSize=8.5, fontName="Helvetica-Oblique",
                           textColor=colors.HexColor("#2C5282"),
                           backColor=colors.HexColor("#EBF4FF"),
                           leftIndent=6, borderPad=4, spaceAfter=4, leading=12)
S_WARN       = make_style("DSWarn", fontSize=8.5, fontName="Helvetica-Oblique",
                           textColor=colors.HexColor("#7B341E"),
                           backColor=colors.HexColor("#FFF5E4"),
                           leftIndent=6, borderPad=4, spaceAfter=4, leading=12)
S_FOOTER     = make_style("DSFooter", fontSize=7.5, textColor=colors.grey,
                           fontName="Helvetica", alignment=TA_CENTER)

# ─── Page Template (header + footer) ──────────────────────────────────────────
def on_page(canvas, doc):
    canvas.saveState()
    w, h = A4

    # Top bar
    canvas.setFillColor(ETAN_NAVY)
    canvas.rect(0, h - 14*mm, w, 14*mm, fill=1, stroke=0)
    canvas.setFillColor(WHITE)
    canvas.setFont("Helvetica-Bold", 9)
    canvas.drawString(MARGIN, h - 9*mm, "eTan Semiconductor Corporation")
    canvas.setFont("Helvetica", 8)
    canvas.drawRightString(w - MARGIN, h - 9*mm, "TRNT-204 • Trinity 8-Pin RISC-V MCU")

    # Teal accent line under header
    canvas.setStrokeColor(ETAN_TEAL)
    canvas.setLineWidth(1.5)
    canvas.line(0, h - 14*mm, w, h - 14*mm)

    # Bottom bar
    canvas.setStrokeColor(ETAN_NAVY)
    canvas.setLineWidth(0.5)
    canvas.line(MARGIN, 14*mm, w - MARGIN, 14*mm)
    canvas.setFillColor(colors.grey)
    canvas.setFont("Helvetica", 7.5)
    canvas.drawString(MARGIN, 9*mm, "Datasheet Rev A — May 2026  •  Confidential Draft")
    canvas.drawRightString(w - MARGIN, 9*mm, f"Page {doc.page}")

    canvas.restoreState()

# ─── Cover Page ───────────────────────────────────────────────────────────────
def cover_page():
    story = []
    story.append(Spacer(1, 3.5*cm))

    # Company
    story.append(Paragraph("eTan Semiconductor Corporation", S_BRAND))
    story.append(Spacer(1, 6*mm))

    # Product name
    story.append(Paragraph("Trinity", S_TITLE))
    story.append(Paragraph("8-Pin RISC-V Microcontroller", S_SUBTITLE))
    story.append(Spacer(1, 4*mm))
    story.append(Paragraph("Product Number: <b>TRNT-204</b>", S_PARTNUM))

    # Divider
    story.append(HRFlowable(width="100%", thickness=2, color=ETAN_TEAL, spaceAfter=8*mm))

    # Feature highlights box
    feature_data = [
        ["CPU Core",        "PicoRV32 — RISC-V RV32IM"],
        ["Clock Speed",     "100 MHz (Xilinx Artix-7)"],
        ["Program Memory",  "4 KB Block RAM (firmware.mem)"],
        ["I/O Pins",        "6 bidirectional (PA0–PA3, PA6, PA7)"],
        ["USART",           "Full-duplex, 9600–115200 baud"],
        ["SPI",             "8-bit master, Mode 0"],
        ["TWI / I2C",       "7-bit addressing master"],
        ["Timer",           "32-bit free-running @ 100 MHz"],
        ["Watchdog",        "~1 s CPU reset timer"],
        ["PORTMUX",         "Firmware-selectable pin routing"],
        ["Package",         "SOIC-8 / Pmod JC (evaluation)"],
        ["Supply Voltage",  "3.3 V"],
    ]
    col_w = [(PAGE_W - 2*MARGIN) * f for f in (0.35, 0.65)]
    tbl = Table(feature_data, colWidths=col_w)
    tbl.setStyle(TableStyle([
        ("BACKGROUND",  (0, 0), (-1, -1), ETAN_GREY),
        ("BACKGROUND",  (0, 0), (0, -1), ETAN_TEAL_L),
        ("TEXTCOLOR",   (0, 0), (0, -1), ETAN_NAVY),
        ("FONTNAME",    (0, 0), (0, -1), "Helvetica-Bold"),
        ("FONTNAME",    (1, 0), (1, -1), "Helvetica"),
        ("FONTSIZE",    (0, 0), (-1, -1), 9),
        ("ROWBACKGROUNDS", (0, 0), (-1, -1), [WHITE, ETAN_GREY]),
        ("GRID",        (0, 0), (-1, -1), 0.4, colors.HexColor("#C0C0C0")),
        ("LEFTPADDING",  (0, 0), (-1, -1), 8),
        ("RIGHTPADDING", (0, 0), (-1, -1), 8),
        ("TOPPADDING",   (0, 0), (-1, -1), 5),
        ("BOTTOMPADDING",(0, 0), (-1, -1), 5),
    ]))
    story.append(tbl)
    story.append(Spacer(1, 8*mm))

    # Pinout ASCII art in styled box
    pinout = (
        "        eTan Trinity TRNT-204\n"
        "   ┌──────────────────────────┐\n"
        "   │ PA7─[1]            [8]─VDD │\n"
        "   │ PA6─[2]  TRNT-204  [7]─PA0 │\n"
        "   │ GND─[3]            [6]─PA3 │\n"
        "   │ PA1─[4]            [5]─PA2 │\n"
        "   └──────────────────────────┘\n"
        "         SOIC-8 Package"
    )
    story.append(Preformatted(pinout, S_CODE))
    story.append(Spacer(1, 10*mm))
    story.append(HRFlowable(width="100%", thickness=0.5, color=colors.grey))
    story.append(Spacer(1, 3*mm))
    story.append(Paragraph(
        "<i>Datasheet Revision A &nbsp;•&nbsp; May 2026 &nbsp;•&nbsp; "
        "Preliminary &nbsp;•&nbsp; Subject to change without notice</i>",
        S_FOOTER))
    story.append(PageBreak())
    return story

# ─── Parse Markdown and build flowables ───────────────────────────────────────
def md_to_story(md_text):
    story = []
    lines = md_text.splitlines()
    i = 0
    in_code = False
    code_buf = []
    in_table = False
    table_rows = []

    def flush_table():
        nonlocal table_rows, in_table
        if not table_rows:
            in_table = False
            return
        # Build reportlab Table
        # First row = header, second row = separator (skip), rest = data
        header = table_rows[0]
        data_rows = table_rows[2:] if len(table_rows) > 2 else []
        all_rows = [header] + data_rows

        n_cols = len(header)
        avail = PAGE_W - 2 * MARGIN
        col_w = [avail / n_cols] * n_cols

        def cell(txt):
            txt = re.sub(r"\*\*(.+?)\*\*", r"<b>\1</b>", txt.strip())
            txt = re.sub(r"`(.+?)`", r"<font name='Courier' size='8'>\1</font>", txt)
            return Paragraph(txt, ParagraphStyle("TC", parent=S_BODY, fontSize=8.5, leading=11))

        tbl_data = [[cell(c) for c in row] for row in all_rows]
        tbl = Table(tbl_data, colWidths=col_w, repeatRows=1)
        style = [
            ("BACKGROUND",   (0, 0), (-1, 0), ETAN_NAVY),
            ("TEXTCOLOR",    (0, 0), (-1, 0), WHITE),
            ("FONTNAME",     (0, 0), (-1, 0), "Helvetica-Bold"),
            ("FONTSIZE",     (0, 0), (-1, 0), 8.5),
            ("ROWBACKGROUNDS",(0, 1), (-1, -1), [WHITE, ETAN_GREY]),
            ("GRID",         (0, 0), (-1, -1), 0.4, colors.HexColor("#B0B0B0")),
            ("LEFTPADDING",  (0, 0), (-1, -1), 6),
            ("RIGHTPADDING", (0, 0), (-1, -1), 6),
            ("TOPPADDING",   (0, 0), (-1, -1), 4),
            ("BOTTOMPADDING",(0, 0), (-1, -1), 4),
            ("VALIGN",       (0, 0), (-1, -1), "TOP"),
        ]
        tbl.setStyle(TableStyle(style))
        story.append(tbl)
        story.append(Spacer(1, 4*mm))
        table_rows = []
        in_table = False

    while i < len(lines):
        line = lines[i]

        # ---- Code block ----
        if line.strip().startswith("```"):
            if in_code:
                # end code block
                code_text = "\n".join(code_buf)
                story.append(Preformatted(code_text, S_CODE))
                story.append(Spacer(1, 2*mm))
                code_buf = []
                in_code = False
            else:
                if in_table:
                    flush_table()
                in_code = True
            i += 1
            continue

        if in_code:
            code_buf.append(line)
            i += 1
            continue

        # ---- Table ----
        if "|" in line and line.strip().startswith("|"):
            cells = [c.strip() for c in line.strip().strip("|").split("|")]
            table_rows.append(cells)
            in_table = True
            i += 1
            continue
        else:
            if in_table:
                flush_table()

        stripped = line.strip()

        # Skip empty lines after flushing
        if not stripped:
            story.append(Spacer(1, 2*mm))
            i += 1
            continue

        # ---- Horizontal rule ----
        if stripped == "---":
            story.append(HRFlowable(width="100%", thickness=0.5, color=colors.HexColor("#C8C8C8"), spaceAfter=4*mm, spaceBefore=4*mm))
            i += 1
            continue

        # ---- Note / Warning blocks ----
        if stripped.startswith("> [!NOTE]") or stripped.startswith("> [!TIP]") or stripped.startswith("> [!IMPORTANT]"):
            note_lines = []
            i += 1
            while i < lines.__len__() and lines[i].strip().startswith(">"):
                note_lines.append(lines[i].strip().lstrip(">").strip())
                i += 1
            story.append(Paragraph("ℹ " + " ".join(note_lines), S_NOTE))
            continue

        if stripped.startswith("> [!WARNING]") or stripped.startswith("> [!CAUTION]"):
            warn_lines = []
            i += 1
            while i < lines.__len__() and lines[i].strip().startswith(">"):
                warn_lines.append(lines[i].strip().lstrip(">").strip())
                i += 1
            story.append(Paragraph("⚠ " + " ".join(warn_lines), S_WARN))
            continue

        if stripped.startswith(">"):
            story.append(Paragraph(stripped.lstrip(">").strip(), S_NOTE))
            i += 1
            continue

        # ---- Headings ----
        h_match = re.match(r"^(#{1,4})\s+(.+)", stripped)
        if h_match:
            level = len(h_match.group(1))
            text  = h_match.group(2)
            # Skip the title/subtitle on page 1 (already on cover)
            if text.strip() in ("eTan Trinity (TRNT-204)", "Product Datasheet"):
                i += 1
                continue
            text = re.sub(r"\*\*(.+?)\*\*", r"<b>\1</b>", text)
            text = re.sub(r"`(.+?)`", r"<font name='Courier' size='9'>\1</font>", text)
            if level == 1:
                story.append(Spacer(1, 4*mm))
                story.append(Paragraph(text, S_H1))
            elif level == 2:
                story.append(Paragraph(text, S_H2))
            elif level == 3:
                story.append(Paragraph(text, S_H3))
            else:
                story.append(Paragraph(f"<b>{text}</b>", S_BODY))
            i += 1
            continue

        # ---- Bullet list ----
        if stripped.startswith("- ") or stripped.startswith("* "):
            text = stripped[2:]
            text = re.sub(r"\*\*(.+?)\*\*", r"<b>\1</b>", text)
            text = re.sub(r"`(.+?)`", r"<font name='Courier' size='8'>\1</font>", text)
            text = re.sub(r"\[(.+?)\]\(.+?\)", r"\1", text)
            p = ParagraphStyle("BulletP", parent=S_BODY, leftIndent=14, bulletIndent=4)
            story.append(Paragraph(f"• {text}", p))
            i += 1
            continue

        # ---- Normal paragraph ----
        # Skip cover title already handled
        if stripped in ("# eTan Trinity (TRNT-204)", "## Product Datasheet", "**Revision A — May 2026**"):
            i += 1
            continue

        text = stripped
        text = re.sub(r"\*\*(.+?)\*\*", r"<b>\1</b>", text)
        text = re.sub(r"\*(.+?)\*",   r"<i>\1</i>", text)
        text = re.sub(r"`(.+?)`", r"<font name='Courier' size='8'>\1</font>", text)
        text = re.sub(r"\[(.+?)\]\(.+?\)", r"\1", text)  # strip links
        if text.startswith("**Revision") or text.startswith("*eTan Semiconductor"):
            story.append(Paragraph(text, S_FOOTER))
        else:
            story.append(Paragraph(text, S_BODY))
        i += 1

    if in_table:
        flush_table()

    return story

# ─── Main ─────────────────────────────────────────────────────────────────────
def main():
    script_dir = os.path.dirname(os.path.abspath(__file__))
    md_path  = os.path.join(script_dir, "trinity_datasheet.md")
    pdf_path = os.path.join(script_dir, "trinity_datasheet.pdf")

    if not os.path.exists(md_path):
        print(f"ERROR: {md_path} not found.")
        sys.exit(1)

    with open(md_path, encoding="utf-8") as f:
        md_text = f.read()

    print("Building PDF...")

    doc = SimpleDocTemplate(
        pdf_path,
        pagesize=A4,
        leftMargin=MARGIN,
        rightMargin=MARGIN,
        topMargin=2.2*cm,
        bottomMargin=2.2*cm,
        title="eTan Trinity TRNT-204 Datasheet",
        author="eTan Semiconductor Corporation",
        subject="8-Pin RISC-V Microcontroller Datasheet",
    )

    story  = cover_page()
    story += md_to_story(md_text)

    doc.build(story, onFirstPage=on_page, onLaterPages=on_page)
    print(f"Done! PDF saved to: {pdf_path}")

if __name__ == "__main__":
    main()
