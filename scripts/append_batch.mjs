import fs from 'node:fs';
import path from 'node:path';

const PROJECT_ROOT = 'C:\\Users\\utsav\\.gemini\\antigravity\\scratch\\ascpi_quest';
const DATA_DIR = path.join(PROJECT_ROOT, 'assets', 'data');
const TEMP_DIR = path.join(PROJECT_ROOT, 'temp_chunks');

const batchPath = process.argv[2];
if (!batchPath) {
  console.error('Usage: node scripts/append_batch.mjs <batch-json-path>');
  process.exit(1);
}

const batch = JSON.parse(fs.readFileSync(batchPath, 'utf8'));

// 1. Append to target assets/data/<category>.json files without overwriting existing items
const addedSummary = {};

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
  addedSummary[catId] = { addedQ, addedFc };
}

// 2. Validate ALL 7 assets/data/*.json files strictly
const allFiles = fs.readdirSync(DATA_DIR).filter((f) => f.endsWith('.json')).sort();
const globalQIds = new Set();
const globalFcIds = new Set();
const tableRows = [];

for (const file of allFiles) {
  const fullPath = path.join(DATA_DIR, file);
  const data = JSON.parse(fs.readFileSync(fullPath, 'utf8'));
  const subtopics = new Set();

  for (const q of data.questions) {
    if (!q.id || globalQIds.has(q.id)) {
      throw new Error(`Duplicate or missing question id "${q.id}" in ${file}`);
    }
    globalQIds.add(q.id);
    if (!Array.isArray(q.options) || q.options.length !== 4) {
      throw new Error(`Question ${q.id} in ${file} must have 4 options`);
    }
    if (typeof q.correctIndex !== 'number' || q.correctIndex < 0 || q.correctIndex > 3) {
      throw new Error(`Question ${q.id} in ${file} has invalid correctIndex: ${q.correctIndex}`);
    }
    if (!q.sourceRef || !q.sourceRef.trim()) {
      throw new Error(`Question ${q.id} in ${file} missing sourceRef`);
    }
    if (!q.clinicalPearl || !q.explanation || !Array.isArray(q.keywordHints)) {
      throw new Error(`Question ${q.id} in ${file} missing clinicalPearl/explanation/keywordHints`);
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
    if (!fc.sourceRef || !fc.sourceRef.trim()) {
      throw new Error(`Flashcard ${fc.id} in ${file} missing sourceRef`);
    }
    if (!fc.front || !fc.back || !fc.audioScript) {
      throw new Error(`Flashcard ${fc.id} in ${file} missing front/back/audioScript`);
    }
    subtopics.add(fc.subtopic);
  }

  const delta = addedSummary[data.categoryId] || { addedQ: 0, addedFc: 0 };
  tableRows.push({
    category: data.category,
    totalQ: data.questions.length,
    addedQ: delta.addedQ,
    totalFc: data.flashcards.length,
    addedFc: delta.addedFc,
    subtopics: subtopics.size,
  });
}

// 3. Update temp_chunks/progress.json
const progressPath = path.join(TEMP_DIR, 'progress.json');
const manifestPath = path.join(TEMP_DIR, 'manifest.json');
const progress = fs.existsSync(progressPath)
  ? JSON.parse(fs.readFileSync(progressPath, 'utf8'))
  : { completedChunks: [], skippedChunks: [], lastBatch: 0 };
const manifest = JSON.parse(fs.readFileSync(manifestPath, 'utf8'));

progress.completedChunks = Array.from(
  new Set([...(progress.completedChunks || []), ...(batch.completedChunks || [])]),
).sort();
progress.skippedChunks = Array.from(
  new Set([...(progress.skippedChunks || []), ...(batch.skippedChunks || [])]),
).sort();
progress.lastBatch = (progress.lastBatch || 0) + 1;
progress.updatedAt = new Date().toISOString();
fs.writeFileSync(progressPath, JSON.stringify(progress, null, 2) + '\n', 'utf8');

const processedCount = progress.completedChunks.length + progress.skippedChunks.length;
const remainingCount = manifest.chunks.length - processedCount;

console.log('VALIDATION PASSED! Zero duplicate IDs, all correctIndex 0-3, all sourceRef non-empty.');
console.log(JSON.stringify({ tableRows, totalChunks: manifest.chunks.length, completed: progress.completedChunks.length, skipped: progress.skippedChunks.length, remaining: remainingCount }, null, 2));
