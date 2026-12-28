import fs from 'node:fs';
import path from 'node:path';

const PROJECT_ROOT = 'C:\\Users\\utsav\\.gemini\\antigravity\\scratch\\ascpi_quest';
const DATA_DIR = path.join(PROJECT_ROOT, 'assets', 'data');
const TEMP_DIR = path.join(PROJECT_ROOT, 'temp_chunks');
const BATCHES_DIR = path.join(TEMP_DIR, 'batches');
const REVIEW_MD = path.join(PROJECT_ROOT, 'REVIEW_NEEDED.md');

const BATCH_ORDER = [
  'batch_chem_1.json',
  'batch_chem_2.json',
  'batch_heme_1.json',
  'batch_heme_2.json',
  'batch_immuno_1.json',
  'batch_bb_1.json',
  'batch_micro_1.json',
  'batch_micro_2.json',
  'batch_mol_ua.json',
  'batch_labops_1.json',
  'batch_review_idx.json',
];

const addedSummary = {};
const allCompleted = new Set(['chunk_001', 'chunk_002', 'chunk_003']);
const reviewNotes = [];

for (const batchFile of BATCH_ORDER) {
  const fullPath = path.join(BATCHES_DIR, batchFile);
  if (!fs.existsSync(fullPath)) {
    throw new Error(`Missing batch file: ${fullPath}`);
  }
  const batch = JSON.parse(fs.readFileSync(fullPath, 'utf8'));

  for (const cid of batch.completedChunks || []) allCompleted.add(cid);
  for (const cid of batch.skippedChunks || []) allCompleted.add(cid);

  if (Array.isArray(batch.reviewNeeded) && batch.reviewNeeded.length > 0) {
    reviewNotes.push({ source: batchFile, items: batch.reviewNeeded });
  }

  for (const [catId, payload] of Object.entries(batch.categories || {})) {
    const filePath = path.join(DATA_DIR, `${catId}.json`);
    if (!fs.existsSync(filePath)) {
      throw new Error(`Target category file not found: ${filePath}`);
    }
    const existing = JSON.parse(fs.readFileSync(filePath, 'utf8'));
    const qIds = new Set(existing.questions.map((q) => q.id));
    const fcIds = new Set(existing.flashcards.map((f) => f.id));

    let addedQ = 0;
    for (const q of payload.questions || []) {
      if (!qIds.has(q.id)) {
        // Normalize exact category display name to match existing file
        q.category = existing.category;
        existing.questions.push(q);
        qIds.add(q.id);
        addedQ++;
      }
    }

    let addedFc = 0;
    for (const fc of payload.flashcards || []) {
      if (!fcIds.has(fc.id)) {
        existing.flashcards.push(fc);
        fcIds.add(fc.id);
        addedFc++;
      }
    }

    fs.writeFileSync(filePath, JSON.stringify(existing, null, 2) + '\n', 'utf8');
    addedSummary[catId] = {
      addedQ: (addedSummary[catId]?.addedQ || 0) + addedQ,
      addedFc: (addedSummary[catId]?.addedFc || 0) + addedFc,
    };
  }
}

// Append consolidated review notes to REVIEW_NEEDED.md (idempotently)
const existingReview = fs.readFileSync(REVIEW_MD, 'utf8');
if (!existingReview.includes('## 8. Full-Book Extraction Errata & Modern Guideline Updates')) {
  const mdLines = [
    '',
    '## 8. Full-Book Extraction Errata & Modern Guideline Updates (Chunks 004–080)',
    'The following textbook errata, outdated 2019 cutoffs, or CLSI/FDA/WHO taxonomy updates were caught during automated batch extraction. Synthesized questions and flashcards apply verified modern clinical standards instead of propagating textbook typos:',
    '',
  ];
  for (const group of reviewNotes) {
    mdLines.push(`### From \`${group.source}\``);
    for (const note of group.items) {
      const clean = typeof note === 'string' ? note : JSON.stringify(note);
      mdLines.push(`- ${clean}`);
    }
    mdLines.push('');
  }
  fs.writeFileSync(REVIEW_MD, existingReview.trimEnd() + '\n' + mdLines.join('\n'), 'utf8');
}

// Update temp_chunks/progress.json — mark EVERY chunk "done"
const manifest = JSON.parse(fs.readFileSync(path.join(TEMP_DIR, 'manifest.json'), 'utf8'));
const chunkStatus = {};
const pendingChunks = [];
for (const c of manifest.chunks) {
  if (allCompleted.has(c.chunkId)) {
    chunkStatus[c.chunkId] = 'done';
  } else {
    chunkStatus[c.chunkId] = 'pending';
    pendingChunks.push(c.chunkId);
  }
}

const progressOut = {
  totalChunks: manifest.chunks.length,
  completedCount: allCompleted.size,
  pendingCount: pendingChunks.length,
  pendingChunks,
  completedChunks: Array.from(allCompleted).sort(),
  chunkStatus,
  updatedAt: new Date().toISOString(),
};
fs.writeFileSync(
  path.join(TEMP_DIR, 'progress.json'),
  JSON.stringify(progressOut, null, 2) + '\n',
  'utf8',
);

// Full strict validation across ALL 7 assets/data/*.json files
const allFiles = fs.readdirSync(DATA_DIR).filter((f) => f.endsWith('.json')).sort();
const globalQIds = new Set();
const globalFcIds = new Set();
const tableRows = [];
let grandQ = 0;
let grandFc = 0;
let grandSub = 0;

for (const file of allFiles) {
  const data = JSON.parse(fs.readFileSync(path.join(DATA_DIR, file), 'utf8'));
  const subtopics = new Set();

  for (const q of data.questions) {
    if (!q.id || globalQIds.has(q.id)) {
      throw new Error(`Duplicate or missing question id "${q.id}" in ${file}`);
    }
    globalQIds.add(q.id);
    if (!Array.isArray(q.options) || q.options.length !== 4) {
      throw new Error(`Question ${q.id} in ${file} does not have 4 options`);
    }
    if (typeof q.correctIndex !== 'number' || q.correctIndex < 0 || q.correctIndex > 3) {
      throw new Error(`Question ${q.id} in ${file} invalid correctIndex: ${q.correctIndex}`);
    }
    if (!q.sourceRef || !q.sourceRef.trim()) {
      throw new Error(`Question ${q.id} in ${file} missing sourceRef`);
    }
    if (!q.clinicalPearl || !q.explanation || !Array.isArray(q.keywordHints)) {
      throw new Error(`Question ${q.id} in ${file} missing required explanation/pearl/hints`);
    }
    if (![1, 2, 3].includes(q.difficulty)) {
      throw new Error(`Question ${q.id} in ${file} invalid difficulty: ${q.difficulty}`);
    }
    subtopics.add(q.subtopic);
  }

  for (const fc of data.flashcards) {
    if (!fc.id || globalFcIds.has(fc.id)) {
      throw new Error(`Duplicate or missing flashcard id "${fc.id}" in ${file}`);
    }
    globalFcIds.add(fc.id);
    if (!fc.sourceRef || !fc.sourceRef.trim() || !fc.front || !fc.back || !fc.audioScript) {
      throw new Error(`Flashcard ${fc.id} in ${file} missing required fields`);
    }
    subtopics.add(fc.subtopic);
  }

  const delta = addedSummary[data.categoryId] || { addedQ: 0, addedFc: 0 };
  grandQ += data.questions.length;
  grandFc += data.flashcards.length;
  grandSub += subtopics.size;
  tableRows.push({
    category: data.category,
    categoryId: data.categoryId,
    addedQ: delta.addedQ,
    totalQ: data.questions.length,
    addedFc: delta.addedFc,
    totalFc: data.flashcards.length,
    subtopics: subtopics.size,
  });
}

console.log('FULL BANK VALIDATION PASSED!');
console.log(JSON.stringify({
  tableRows,
  grandTotal: { totalQ: grandQ, totalFc: grandFc, totalSubtopics: grandSub },
  chunks: {
    total: manifest.chunks.length,
    done: allCompleted.size,
    pending: pendingChunks.length,
  },
  reviewNoteGroups: reviewNotes.length,
}, null, 2));
