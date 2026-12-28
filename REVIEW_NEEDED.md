# Clinical & Content Items Flagged for Review (`REVIEW_NEEDED.md`)

Per ASCPi Quest's clinical accuracy protocol, any ambiguous cutoff, recent guideline transition, or source discrepancy is logged here instead of guessed.

## 1. Content Guideline URL Mismatch (HT/HTL vs. MLS(ASCPi))
- **Item:** One of the supplied URLs points to `ascp_ascpi_ht_htl_content_guideline.pdf` (Histotechnician / Histotechnologist), whereas the requested Full Track & Categorical Tracks follow the **MLS(ASCPi)** Generalist blueprint (Blood Banking 17–22%, Chemistry 17–22%, Hematology 17–22%, Microbiology 17–22%, Urinalysis & Body Fluids 5–10%, Immunology 5–10%, Lab Operations 5–10%).
- **Action Taken:** Built all tracks, blueprints, and sample questions strictly against the official **MLS(ASCPi)** content outline. If Raveena also wants a Histotechnology (`HT`/`HTL`) track added later, confirm and we can add it as a separate specialty track.

## 2. Blood Donor Hemoglobin Threshold for Female Donors (FDA Optional Provision)
- **Item:** Standard FDA/AABB minimum hemoglobin is `>= 13.0 g/dL` (Hct `>= 39%`) for males and `>= 12.5 g/dL` (Hct `>= 38%`) for females. However, FDA regulations permit blood establishments with approved iron-management safeguards to accept female donors at `12.0–12.5 g/dL` (Hct `36–38%`).
- **Action Taken:** Questions use the universally accepted primary FDA/AABB thresholds (`>= 12.5 g/dL` female, `>= 13.0 g/dL` male) and note the optional safeguard policy in the explanation. Please confirm whether your local ASCPi review notes emphasize only the standard `12.5 / 13.0 g/dL` figures.

## 3. Recent Fungal & Bacterial Taxonomy Transitions (CLSI M64)
- **Item:** *Candida auris* has been phylogenetically reclassified as ***Candidozyma auris*** in recent mycology literature, while many clinical MALDI-TOF databases and older review books (including *SUCCESS! 5th Ed.*, 2019/2020) still print *Candida auris*. Similarly, *Propionibacterium acnes* -> *Cutibacterium acnes* and *Clostridium difficile* -> *Clostridioides difficile*.
- **Action Taken:** Included both current and historical names in explanations per CLSI M64 transition guidance (`Candidozyma auris`, formerly `Candida auris`) so Raveena recognizes either phrasing on the exam.

## 4. CDC PHIL Microscopy Image Assets
- **Item:** High-resolution public-domain microscopy images from CDC PHIL (e.g., *Plasmodium falciparum* ring forms, Auer rods, *Cryptococcus* India ink, urine casts) have not yet been downloaded into `assets/microscopy/`.
- **Action Taken:** Added `imageAsset: null` in the initial verified JSON items and prepared `assets/microscopy/` + UI support in `QuestionCard` so image-based microscopy questions display cleanly as soon as verified CDC PHIL PNG/JPG files are added.
