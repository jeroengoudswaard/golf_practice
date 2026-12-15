enum Contact { clean, fat, thin, heel, other }

class PracticeShot {
  final String id, clubId;
  final int index;
  final double targetMeters;
  final double? measuredMeters;
  final bool? success;
  final Contact? contact;

  /// Set when the shot was changed after it was recorded. Used by the
  /// cloud merge: the later edit wins.
  final DateTime? editedAt;

  const PracticeShot({
    required this.id,
    required this.index,
    required this.clubId,
    required this.targetMeters,
    this.measuredMeters,
    this.success,
    this.contact,
    this.editedAt,
  });

  bool get isMishit =>
      contact == Contact.fat ||
      contact == Contact.thin ||
      contact == Contact.heel;

  void validate() {
    if (id.isEmpty ||
        index < 0 ||
        clubId.isEmpty ||
        !targetMeters.isFinite ||
        targetMeters < 0 ||
        (measuredMeters != null &&
            (!measuredMeters!.isFinite || measuredMeters! < 0))) {
      throw ArgumentError('Invalid shot');
    }
  }

  /// [clearContact] is needed because `contact: null` means "keep".
  PracticeShot copyWith({
    String? clubId,
    double? measuredMeters,
    bool? success,
    Contact? contact,
    bool clearContact = false,
    DateTime? editedAt,
  }) =>
      PracticeShot(
        id: id,
        index: index,
        clubId: clubId ?? this.clubId,
        targetMeters: targetMeters,
        measuredMeters: measuredMeters ?? this.measuredMeters,
        success: success ?? this.success,
        contact: clearContact ? null : (contact ?? this.contact),
        editedAt: editedAt ?? this.editedAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'index': index,
        'clubId': clubId,
        'targetMeters': targetMeters,
        'measuredMeters': measuredMeters,
        'success': success,
        'contact': contact?.name,
        if (editedAt != null) 'editedAt': editedAt!.toUtc().toIso8601String(),
      };

  factory PracticeShot.fromJson(Map<String, dynamic> j) => PracticeShot(
        id: j['id'] as String,
        index: j['index'] as int,
        clubId: j['clubId'] as String,
        targetMeters: (j['targetMeters'] as num).toDouble(),
        measuredMeters: (j['measuredMeters'] as num?)?.toDouble(),
        success: j['success'] as bool?,
        contact: j['contact'] == null
            ? null
            : Contact.values.byName(j['contact'] as String),
        editedAt: j['editedAt'] == null
            ? null
            : DateTime.parse(j['editedAt'] as String),
      )..validate();
}
