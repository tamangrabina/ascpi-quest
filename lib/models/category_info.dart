import 'package:flutter/material.dart';

enum StudyTrack {
  fullAscpi,
  bloodBanking,
  chemistry,
  hematology,
  microbiology,
  urinalysis,
  immunology,
  labOperations,
}

extension StudyTrackExt on StudyTrack {
  String get id => name;

  String get title {
    switch (this) {
      case StudyTrack.fullAscpi:
        return 'Full ASCPi Generalist';
      case StudyTrack.bloodBanking:
        return 'Blood Banking (BB)';
      case StudyTrack.chemistry:
        return 'Chemistry (C)';
      case StudyTrack.hematology:
        return 'Hematology (H)';
      case StudyTrack.microbiology:
        return 'Microbiology (M)';
      case StudyTrack.urinalysis:
        return 'Urinalysis & Body Fluids';
      case StudyTrack.immunology:
        return 'Immunology (I)';
      case StudyTrack.labOperations:
        return 'Lab Operations Drill';
    }
  }

  String get shortBadge {
    switch (this) {
      case StudyTrack.fullAscpi:
        return 'MLS(ASCPi) Full';
      case StudyTrack.bloodBanking:
        return 'BB Track';
      case StudyTrack.chemistry:
        return 'Chem Track';
      case StudyTrack.hematology:
        return 'Heme Track';
      case StudyTrack.microbiology:
        return 'Micro Track';
      case StudyTrack.urinalysis:
        return 'UA/BF Track';
      case StudyTrack.immunology:
        return 'Immuno Track';
      case StudyTrack.labOperations:
        return 'Lab Ops';
    }
  }

  String get subtitle {
    switch (this) {
      case StudyTrack.fullAscpi:
        return '100 Qs · 2.5 hrs · Official 7-domain weights · Pass 400/999';
      case StudyTrack.bloodBanking:
        return 'Deep specialty focus: ABO, Rh, HDFN, Antibodies & Transfusion';
      case StudyTrack.chemistry:
        return 'Deep specialty focus: Diabetes, ABG, Electrolytes, Lipids & Cardiac';
      case StudyTrack.hematology:
        return 'Deep specialty focus: Anemias, Leukemias, Coagulation & Hgb';
      case StudyTrack.microbiology:
        return 'Deep specialty focus: Bacteriology, Mycology, Mycobacteria & Parasites';
      case StudyTrack.urinalysis:
        return 'Focused drills: Dipstick, Casts, Crystals, CSF & Synovial Fluid';
      case StudyTrack.immunology:
        return 'Focused drills: Immunoglobulins, Autoimmune, Viral Serology & HIV';
      case StudyTrack.labOperations:
        return 'Focused drills: Westgard QC, Lab Math, Safety & Spectrophotometry';
    }
  }

  bool get isFullTrack => this == StudyTrack.fullAscpi;

  String? get focusCategoryId {
    switch (this) {
      case StudyTrack.fullAscpi:
        return null;
      case StudyTrack.bloodBanking:
        return 'blood_banking';
      case StudyTrack.chemistry:
        return 'chemistry';
      case StudyTrack.hematology:
        return 'hematology';
      case StudyTrack.microbiology:
        return 'microbiology';
      case StudyTrack.urinalysis:
        return 'urinalysis';
      case StudyTrack.immunology:
        return 'immunology';
      case StudyTrack.labOperations:
        return 'lab_operations';
    }
  }

  static StudyTrack fromId(String? id) {
    for (final t in StudyTrack.values) {
      if (t.id == id) return t;
    }
    return StudyTrack.fullAscpi;
  }
}

class CategoryInfo {
  final String id;
  final String name;
  final String shortCode;
  final String assetPath;
  final int examWeightMin;
  final int examWeightMax;
  final double targetMockWeight;
  final Color color;
  final IconData icon;
  final String tagline;

  const CategoryInfo({
    required this.id,
    required this.name,
    required this.shortCode,
    required this.assetPath,
    required this.examWeightMin,
    required this.examWeightMax,
    required this.targetMockWeight,
    required this.color,
    required this.icon,
    required this.tagline,
  });

  String get weightLabel => '$examWeightMin–$examWeightMax%';
}

const List<CategoryInfo> kAscpiCategories = [
  CategoryInfo(
    id: 'blood_banking',
    name: 'Blood Banking',
    shortCode: 'BB',
    assetPath: 'assets/data/blood_banking.json',
    examWeightMin: 17,
    examWeightMax: 22,
    targetMockWeight: 0.20,
    color: Color(0xFFE53935),
    icon: Icons.bloodtype_rounded,
    tagline: 'ABO, Rh, Donor Rules, HDFN & Antibody ID',
  ),
  CategoryInfo(
    id: 'chemistry',
    name: 'Chemistry',
    shortCode: 'CH',
    assetPath: 'assets/data/chemistry.json',
    examWeightMin: 17,
    examWeightMax: 22,
    targetMockWeight: 0.20,
    color: Color(0xFF1E88E5),
    icon: Icons.science_rounded,
    tagline: 'Carbs, ABGs, Electrolytes, Lipids & Enzymes',
  ),
  CategoryInfo(
    id: 'hematology',
    name: 'Hematology',
    shortCode: 'HM',
    assetPath: 'assets/data/hematology.json',
    examWeightMin: 17,
    examWeightMax: 22,
    targetMockWeight: 0.20,
    color: Color(0xFF8E24AA),
    icon: Icons.biotech_rounded,
    tagline: 'RBCs, Leukemias, Hemostasis & Hemoglobinopathies',
  ),
  CategoryInfo(
    id: 'microbiology',
    name: 'Microbiology',
    shortCode: 'MB',
    assetPath: 'assets/data/microbiology.json',
    examWeightMin: 17,
    examWeightMax: 22,
    targetMockWeight: 0.20,
    color: Color(0xFF2E7D32),
    icon: Icons.coronavirus_rounded,
    tagline: 'Bacteriology, Mycology, Mycobacteria & Parasitology',
  ),
  CategoryInfo(
    id: 'urinalysis',
    name: 'Urinalysis & Body Fluids',
    shortCode: 'UA',
    assetPath: 'assets/data/urinalysis.json',
    examWeightMin: 5,
    examWeightMax: 10,
    targetMockWeight: 0.07,
    color: Color(0xFFF59E0B),
    icon: Icons.water_drop_rounded,
    tagline: 'Reagent Strips, Casts, Crystals, CSF & Synovial',
  ),
  CategoryInfo(
    id: 'immunology',
    name: 'Immunology',
    shortCode: 'IM',
    assetPath: 'assets/data/immunology.json',
    examWeightMin: 5,
    examWeightMax: 10,
    targetMockWeight: 0.07,
    color: Color(0xFF00ACC1),
    icon: Icons.shield_rounded,
    tagline: 'Ig Classes, Autoimmune, Viral Serology & HIV',
  ),
  CategoryInfo(
    id: 'lab_operations',
    name: 'Laboratory Operations',
    shortCode: 'LO',
    assetPath: 'assets/data/lab_operations.json',
    examWeightMin: 5,
    examWeightMax: 10,
    targetMockWeight: 0.06,
    color: Color(0xFF5C6BC0),
    icon: Icons.analytics_rounded,
    tagline: 'Westgard QC, Lab Math, Safety & Spectrophotometry',
  ),
];

CategoryInfo categoryById(String id) {
  return kAscpiCategories.firstWhere(
    (c) => c.id == id,
    orElse: () => kAscpiCategories.first,
  );
}
