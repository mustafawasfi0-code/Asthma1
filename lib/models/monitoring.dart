enum PeakFlowZone { green, yellow, red, unavailable }

/// GINA 2024 symptom override (doctor's rule): a PEF in the Green zone can
/// never be the final result when the patient logged ANY symptom today -- it
/// becomes Yellow. Yellow stays Yellow, Red stays Red (Red is more severe).
PeakFlowZone applySymptomOverride(
  PeakFlowZone pefZone, {
  required bool hasSymptomsToday,
}) {
  if (hasSymptomsToday && pefZone == PeakFlowZone.green) {
    return PeakFlowZone.yellow;
  }
  return pefZone;
}

class PeakFlowAssessment {
  const PeakFlowAssessment({
    required this.readings,
    required this.highest,
    required this.personalBest,
    required this.percentage,
    required this.zone,
    this.symptomOverride = false,
  });

  final List<int> readings;
  final int highest;
  final int? personalBest;
  final double? percentage;
  /// The FINAL zone (after the symptom override). This is the value that is
  /// saved to the database and shown everywhere.
  final PeakFlowZone zone;

  /// True when PEF alone would have been Green but symptoms logged today
  /// moved the result to Yellow.
  final bool symptomOverride;

  /// [personalBest] is the baseline (the patient's Predicted PEF).
  factory PeakFlowAssessment.calculate(
    List<int> readings,
    int? personalBest, {
    bool hasSymptomsToday = false,
  }) {
    if (readings.length != 3 ||
        readings.any((value) => value < 1 || value > 1000)) {
      throw const FormatException('Exactly three valid readings are required');
    }
    final highest = readings.reduce((a, b) => a > b ? a : b);
    if (personalBest == null || personalBest <= 0 || personalBest > 1000) {
      return PeakFlowAssessment(
        readings: List.unmodifiable(readings),
        highest: highest,
        personalBest: personalBest,
        percentage: null,
        zone: PeakFlowZone.unavailable,
      );
    }
    final percentage = highest / personalBest * 100;
    final pefZone = percentage >= 80
        ? PeakFlowZone.green
        : percentage >= 50
        ? PeakFlowZone.yellow
        : PeakFlowZone.red;
    final zone = applySymptomOverride(
      pefZone,
      hasSymptomsToday: hasSymptomsToday,
    );
    return PeakFlowAssessment(
      readings: List.unmodifiable(readings),
      highest: highest,
      personalBest: personalBest,
      percentage: percentage,
      zone: zone,
      symptomOverride: zone != pefZone,
    );
  }
}

class DoctorReportData {
  const DoctorReportData({
    required this.profile,
    required this.emergencyContact,
    required this.medications,
    required this.peakFlows,
    required this.symptoms,
    required this.triggers,
  });

  final Map<String, dynamic>? profile;
  final Map<String, dynamic>? emergencyContact;
  final List<Map<String, dynamic>> medications;
  final List<Map<String, dynamic>> peakFlows;
  final List<Map<String, dynamic>> symptoms;
  final List<Map<String, dynamic>> triggers;
}