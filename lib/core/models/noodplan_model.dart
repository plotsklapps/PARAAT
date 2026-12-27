class PersonalEmergencyPlan {
  const PersonalEmergencyPlan({
    this.province = 'Utrecht',
    this.adultsCount = 2,
    this.childrenCount = 0,
    this.localMeetingPoint = '',
    this.regionalMeetingPoint = '',
    this.emergencyContactName = '',
    this.emergencyContactPhone = '',
    this.utilityShutoffNotes = '',
    this.medicalNotes = '',
    this.neighborHelpNotes = '',
    this.lastKitCheckIso,
  });

  final String province;
  final int adultsCount;
  final int childrenCount;
  final String localMeetingPoint;
  final String regionalMeetingPoint;
  final String emergencyContactName;
  final String emergencyContactPhone;
  final String utilityShutoffNotes;
  final String medicalNotes;
  final String neighborHelpNotes;
  final String? lastKitCheckIso;

  /// Officiële Denk vooruit-richtlijn: 3 liter per persoon per dag voor 72 uur.
  int get recommendedWaterLiters => (adultsCount + childrenCount) * 9;

  /// Officiële Denk vooruit-richtlijn contant geld: ca. €70 per volwassene + €30 per kind.
  int get recommendedCashEuros => adultsCount * 70 + childrenCount * 30;

  int get filledStepsCount {
    var count = 0;
    if (localMeetingPoint.trim().isNotEmpty) count++;
    if (regionalMeetingPoint.trim().isNotEmpty) count++;
    if (emergencyContactName.trim().isNotEmpty ||
        emergencyContactPhone.trim().isNotEmpty) {
      count++;
    }
    if (utilityShutoffNotes.trim().isNotEmpty) count++;
    if (neighborHelpNotes.trim().isNotEmpty) count++;
    return count;
  }

  DateTime? get lastKitCheckDate =>
      lastKitCheckIso == null ? null : DateTime.tryParse(lastKitCheckIso!);

  bool get isKitCheckOverdue {
    final last = lastKitCheckDate;
    if (last == null) return true;
    return DateTime.now().difference(last).inDays >= 180;
  }

  PersonalEmergencyPlan copyWith({
    String? province,
    int? adultsCount,
    int? childrenCount,
    String? localMeetingPoint,
    String? regionalMeetingPoint,
    String? emergencyContactName,
    String? emergencyContactPhone,
    String? utilityShutoffNotes,
    String? medicalNotes,
    String? neighborHelpNotes,
    String? lastKitCheckIso,
  }) {
    return PersonalEmergencyPlan(
      province: province ?? this.province,
      adultsCount: adultsCount ?? this.adultsCount,
      childrenCount: childrenCount ?? this.childrenCount,
      localMeetingPoint: localMeetingPoint ?? this.localMeetingPoint,
      regionalMeetingPoint: regionalMeetingPoint ?? this.regionalMeetingPoint,
      emergencyContactName: emergencyContactName ?? this.emergencyContactName,
      emergencyContactPhone:
          emergencyContactPhone ?? this.emergencyContactPhone,
      utilityShutoffNotes: utilityShutoffNotes ?? this.utilityShutoffNotes,
      medicalNotes: medicalNotes ?? this.medicalNotes,
      neighborHelpNotes: neighborHelpNotes ?? this.neighborHelpNotes,
      lastKitCheckIso: lastKitCheckIso ?? this.lastKitCheckIso,
    );
  }

  Map<String, dynamic> toJson() => {
        'province': province,
        'adultsCount': adultsCount,
        'childrenCount': childrenCount,
        'localMeetingPoint': localMeetingPoint,
        'regionalMeetingPoint': regionalMeetingPoint,
        'emergencyContactName': emergencyContactName,
        'emergencyContactPhone': emergencyContactPhone,
        'utilityShutoffNotes': utilityShutoffNotes,
        'medicalNotes': medicalNotes,
        'neighborHelpNotes': neighborHelpNotes,
        'lastKitCheckIso': lastKitCheckIso,
      };

  factory PersonalEmergencyPlan.fromJson(Map<String, dynamic> json) {
    return PersonalEmergencyPlan(
      province: json['province'] as String? ?? 'Utrecht',
      adultsCount: (json['adultsCount'] as num?)?.toInt() ?? 2,
      childrenCount: (json['childrenCount'] as num?)?.toInt() ?? 0,
      localMeetingPoint: json['localMeetingPoint'] as String? ?? '',
      regionalMeetingPoint: json['regionalMeetingPoint'] as String? ?? '',
      emergencyContactName: json['emergencyContactName'] as String? ?? '',
      emergencyContactPhone: json['emergencyContactPhone'] as String? ?? '',
      utilityShutoffNotes: json['utilityShutoffNotes'] as String? ?? '',
      medicalNotes: json['medicalNotes'] as String? ?? '',
      neighborHelpNotes: json['neighborHelpNotes'] as String? ?? '',
      lastKitCheckIso: json['lastKitCheckIso'] as String?,
    );
  }
}
