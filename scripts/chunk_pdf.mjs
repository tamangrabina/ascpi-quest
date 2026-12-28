import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';

const require = createRequire('C:\\Users\\utsav\\.gemini\\antigravity\\brain\\108a4a6f-f68a-4c50-9298-7d3cc7db1289\\scratch\\pdf_tools\\package.json');
const pdfjsLib = await import('file:///C:/Users/utsav/.gemini/antigravity/brain/108a4a6f-f68a-4c50-9298-7d3cc7db1289/scratch/pdf_tools/node_modules/pdfjs-dist/legacy/build/pdf.mjs');

const pdfPath = process.argv[2];
const outDir = process.argv[3] || 'temp_chunks';
const chunkSize = parseInt(process.argv[4] || '15', 10);

const CATEGORY_KEYWORDS = {
  blood_banking: [
    'immunohematology', 'blood bank', 'abo ', 'antiglobulin', 'rhig',
    'duffy', 'kidd', 'kell', 'crossmatch', 'transfusion', 'donor', 'hdfn',
    'direct antiglobulin', 'antibody screen', 'weak d', 'rouleaux',
  ],
  chemistry: [
    'clinical chemistry', 'glucose', 'diabetes', 'hba1c', 'electrolyte',
    'anion gap', 'bilirubin', 'cholesterol', 'triglyceride', 'troponin',
    'thyroid', 'acid-base', 'pco2', 'hco3', 'enzyme', 'creatinine', 'bun',
  ],
  hematology: [
    'hematology', 'hemostasis', 'coagulation', 'mcv', 'mchc', 'rdw',
    'anemia', 'leukemia', 'myeloblast', 'auer rod', 'aptt', 'prothrombin',
    'platelet', 'von willebrand', 'hemoglobin electrophoresis', 'thalassemia',
    'reticulocyte', 'fibrinogen', 'd-dimer',
  ],
  microbiology: [
    'bacteriology', 'mycology', 'parasitology', 'virology', 'microbiology',
    'gram stain', 'macconkey', 'streptococcus', 'staphylococcus', 'mycobacterium',
    'plasmodium', 'candida', 'candidozyma', 'clostridioides', 'enterobacterales',
    'antimicrobial', 'catalase', 'oxidase', 'agar', 'colony',
  ],
  immunology: [
    'immunology', 'serology', 'immunoglobulin', 'complement', 'hypersensitivity',
    'autoantibody', 'ana ', 'lupus', 'hepatitis b', 'hbsag', 'hiv', 'elisa',
    'cytokine', 't-cell', 'b-cell', 'mhc', 'hla',
  ],
  urinalysis: [
    'urinalysis', 'body fluids', 'reagent strip', 'leukocyte esterase',
    'nitrite', 'urine cast', 'calcium oxalate', 'cerebrospinal fluid', 'csf',
    'synovial fluid', 'monosodium urate', 'cppd', 'specific gravity', 'ketone',
  ],
  lab_operations: [
    'laboratory calculations', 'quality assessment', 'quality control',
    'westgard', 'levey-jennings', 'clia', 'osha', 'nfpa', 'spectrophotometry',
    'beer-lambert', 'sensitivity', 'specificity', 'dilution', 'management',
    'laboratory information system', 'biosafety', 'standard deviation',
  ],
};

const CATEGORY_DISPLAY = {
  blood_banking: 'Blood Banking',
  chemistry: 'Chemistry',
  hematology: 'Hematology',
  microbiology: 'Microbiology',
  immunology: 'Immunology',
  urinalysis: 'Urinalysis & Body Fluids',
  lab_operations: 'Laboratory Operations',
};

function detectCategories(text) {
  const lower = text.toLowerCase();
  const scores = [];
  for (const [catId, kws] of Object.entries(CATEGORY_KEYWORDS)) {
    let score = 0;
    for (const kw of kws) {
      let idx = 0;
      while ((idx = lower.indexOf(kw, idx)) !== -1) {
        score++;
        idx += kw.length;
      }
    }
    if (score > 0) scores.push([catId, score]);
  }
  if (scores.length === 0) return ['lab_operations'];
  scores.sort((a, b) => b[1] - a[1]);
  const selected = [scores[0][0]];
  if (scores.length > 1 && scores[1][1] >= Math.max(8, scores[0][1] * 0.45)) {
    selected.push(scores[1][0]);
  }
  return selected;
}

fs.mkdirSync(outDir, { recursive: true });
const data = new Uint8Array(fs.readFileSync(pdfPath));
const doc = await pdfjsLib.getDocument({ data, useSystemFonts: true, verbosity: 0 }).promise;
const totalPages = doc.numPages;

const manifest = {
  sourcePdf: path.basename(pdfPath),
  totalPages,
  chunkSize,
  chunks: [],
};

let chunkIdx = 0;
for (let start = 1; start <= totalPages; start += chunkSize) {
  chunkIdx++;
  const end = Math.min(start + chunkSize - 1, totalPages);
  const parts = [];
  for (let p = start; p <= end; p++) {
    const page = await doc.getPage(p);
    const tc = await page.getTextContent();
    let pageText = '';
    let lastY = null;
    for (const item of tc.items) {
      if (lastY !== null && Math.abs(item.transform[5] - lastY) > 4) {
        pageText += '\n';
      } else if (pageText.length > 0 && !pageText.endsWith(' ') && !pageText.endsWith('\n')) {
        pageText += ' ';
      }
      pageText += item.str;
      lastY = item.transform[5];
    }
    parts.push(`--- PAGE ${p} ---\n${pageText.trim()}\n`);
  }

  const fullText = parts.join('\n');
  const filename = `chunk_${String(chunkIdx).padStart(3, '0')}_p${String(start).padStart(4, '0')}-${String(end).padStart(4, '0')}.txt`;
  fs.writeFileSync(path.join(outDir, filename), fullText, 'utf8');

  const detected = detectCategories(fullText);
  manifest.chunks.push({
    chunkId: `chunk_${String(chunkIdx).padStart(3, '0')}`,
    file: `temp_chunks/${filename}`,
    startPage: start,
    endPage: end,
    charCount: fullText.length,
    primaryCategory: detected[0],
    detectedCategories: detected,
    categoryNames: detected.map((c) => CATEGORY_DISPLAY[c]),
  });
}

fs.writeFileSync(path.join(outDir, 'manifest.json'), JSON.stringify(manifest, null, 2), 'utf8');
const progressPath = path.join(outDir, 'progress.json');
if (!fs.existsSync(progressPath)) {
  fs.writeFileSync(progressPath, JSON.stringify({ completedChunks: [], lastBatch: 0 }, null, 2), 'utf8');
}
console.log(`Extracted ${totalPages} pages into ${chunkIdx} chunks inside ${outDir} and wrote manifest.json.`);
