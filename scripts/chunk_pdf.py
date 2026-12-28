#!/usr/bin/env python3
"""
Extracts an ASCPi study PDF page-by-page into 15-page chunks inside temp_chunks/
with `--- PAGE X ---` markers, auto-detects ASCPi categories per chunk, and writes
temp_chunks/manifest.json.

Usage:
  python scripts/chunk_pdf.py <path-to-pdf> [--chunk-size 15]
"""

import argparse
import json
import os
import re
import sys
from pathlib import Path

try:
    from pypdf import PdfReader
except ImportError:
    print("pypdf not found. Install with: pip install pypdf", file=sys.stderr)
    sys.exit(1)

CATEGORY_KEYWORDS = {
    "blood_banking": [
        "immunohematology", "blood bank", "abo ", "antiglobulin", "rhig",
        "duffy", "kidd", "kell", "crossmatch", "transfusion", "donor", "hdfn",
        "direct antiglobulin", "antibody screen", "weak d", "rouleaux",
    ],
    "chemistry": [
        "clinical chemistry", "glucose", "diabetes", "hba1c", "electrolyte",
        "anion gap", "bilirubin", "cholesterol", "triglyceride", "troponin",
        "thyroid", "acid-base", "pco2", "hco3", "enzyme", "creatinine", "bun",
    ],
    "hematology": [
        "hematology", "hemostasis", "coagulation", "mcv", "mchc", "rdw",
        "anemia", "leukemia", "myeloblast", "auer rod", "aptt", "prothrombin",
        "platelet", "von willebrand", "hemoglobin electrophoresis", "thalassemia",
        "reticulocyte", "fibrinogen", "d-dimer",
    ],
    "microbiology": [
        "bacteriology", "mycology", "parasitology", "virology", "microbiology",
        "gram stain", "macconkey", "streptococcus", "staphylococcus", "mycobacterium",
        "plasmodium", "candida", "candidozyma", "clostridioides", "enterobacterales",
        "antimicrobial", "catalase", "oxidase", "agar", "colony",
    ],
    "immunology": [
        "immunology", "serology", "immunoglobulin", "complement", "hypersensitivity",
        "autoantibody", "ana ", "lupus", "hepatitis b", "hbsag", "hiv", "elisa",
        "cytokine", "t-cell", "b-cell", "mhc", "hla",
    ],
    "urinalysis": [
        "urinalysis", "body fluids", "reagent strip", "leukocyte esterase",
        "nitrite", "urine cast", "calcium oxalate", "cerebrospinal fluid", "csf",
        "synovial fluid", "monosodium urate", "cppd", "specific gravity", "ketone",
    ],
    "lab_operations": [
        "laboratory calculations", "quality assessment", "quality control",
        "westgard", "levey-jennings", "clia", "osha", "nfpa", "spectrophotometry",
        "beer-lambert", "sensitivity", "specificity", "dilution", "management",
        "laboratory information system", "lis", "biosafety", "standard deviation",
    ],
}

CATEGORY_DISPLAY = {
    "blood_banking": "Blood Banking",
    "chemistry": "Chemistry",
    "hematology": "Hematology",
    "microbiology": "Microbiology",
    "immunology": "Immunology",
    "urinalysis": "Urinalysis & Body Fluids",
    "lab_operations": "Laboratory Operations",
}


def detect_categories(text: str) -> list[str]:
    lower = text.lower()
    scores = {}
    for cat_id, keywords in CATEGORY_KEYWORDS.items():
        score = sum(lower.count(kw) for kw in keywords)
        if score > 0:
            scores[cat_id] = score
    if not scores:
        return ["lab_operations"]
    ranked = sorted(scores.items(), key=lambda kv: kv[1], reverse=True)
    top_score = ranked[0][1]
    selected = [ranked[0][0]]
    if len(ranked) > 1 and ranked[1][1] >= max(8, top_score * 0.45):
        selected.append(ranked[1][0])
    return selected


def chunk_pdf(pdf_path: Path, out_dir: Path, chunk_size: int = 15) -> None:
    out_dir.mkdir(parents=True, exist_ok=True)
    reader = PdfReader(str(pdf_path))
    total_pages = len(reader.pages)
    manifest = {
        "sourcePdf": pdf_path.name,
        "totalPages": total_pages,
        "chunkSize": chunk_size,
        "chunks": [],
    }

    chunk_idx = 0
    for start in range(0, total_pages, chunk_size):
        chunk_idx += 1
        end = min(start + chunk_size, total_pages)
        parts = []
        for p in range(start, end):
            page_num = p + 1
            raw = reader.pages[p].extract_text() or ""
            cleaned = re.sub(r"\r\n?", "\n", raw).strip()
            parts.append(f"--- PAGE {page_num} ---\n{cleaned}\n")

        full_text = "\n".join(parts)
        filename = f"chunk_{chunk_idx:03d}_p{start + 1:04d}-{end:04d}.txt"
        chunk_path = out_dir / filename
        chunk_path.write_text(full_text, encoding="utf-8")

        detected = detect_categories(full_text)
        manifest["chunks"].append({
            "chunkId": f"chunk_{chunk_idx:03d}",
            "file": f"temp_chunks/{filename}",
            "startPage": start + 1,
            "endPage": end,
            "charCount": len(full_text),
            "primaryCategory": detected[0],
            "detectedCategories": detected,
            "categoryNames": [CATEGORY_DISPLAY[c] for c in detected],
        })

    manifest_path = out_dir / "manifest.json"
    manifest_path.write_text(json.dumps(manifest, indent=2), encoding="utf-8")

    progress_path = out_dir / "progress.json"
    if not progress_path.exists():
        progress_path.write_text(
            json.dumps({"completedChunks": [], "lastBatch": 0}, indent=2),
            encoding="utf-8",
        )
    print(f"Extracted {total_pages} pages into {chunk_idx} chunks at {out_dir}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("pdf_path", type=Path)
    parser.add_argument("--out-dir", type=Path, default=Path("temp_chunks"))
    parser.add_argument("--chunk-size", type=int, default=15)
    args = parser.parse_args()
    chunk_pdf(args.pdf_path, args.out_dir, args.chunk_size)
