import 'shot_shape.dart';

enum Contact { clean, fat, thin, heel, other }

class PracticeShot {
  final String id, clubId;
  final int index;
  final double targetMeters;
  final double? measuredMeters;
  final bool? success;
  final Contact? contact;

  /// Shape drills: the called curve, and why the shot missed.
  final ShotShape? shape;
  final ShapeMiss? shapeMiss;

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
    this.shape,
    this.shapeMiss,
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
    ShapeMiss? shapeMiss,
    bool clearShapeMiss = false,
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
        shape: shape,
        shapeMiss: clearShapeMiss ? null : (shapeMiss ?? this.shapeMiss),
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
        if (shape != null) 'shape': shape!.name,
        if (shapeMiss != null) 'shapeMiss': shapeMiss!.name,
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
        shape: j['shape'] == null
            ? null
            : ShotShape.values.byName(j['shape'] as String),
        shapeMiss: j['shapeMiss'] == null
            ? null
            : ShapeMiss.values.byName(j['shapeMiss'] as String),
      )..validate();
}
