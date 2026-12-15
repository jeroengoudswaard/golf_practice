enum PracticeArea { driver, woods, longIrons, wedges, chipping, putting }

enum MeasurementType { success, carry, proximity, make }

enum TargetMode { random, ladder, fixed }

/// A drill: an area, how a shot is scored, and how targets are chosen.
/// Built-in drills have no [name] (their label comes from AppStrings);
/// custom drills carry the name the player gave them.
class Drill {
  final String id;
  final String? name;
  final PracticeArea area;
  final MeasurementType measurement;
  final TargetMode mode;
  final double minDistance, maxDistance, tolerance;
  final int maxShots;

  /// Shape drill: each shot has a called curve (fade/draw) instead of a
  /// distance. Scored Hit/Miss, with the type of miss.
  final bool shape;

  const Drill({
    required this.id,
    this.name,
    required this.area,
    required this.measurement,
    required this.mode,
    required this.minDistance,
    required this.maxDistance,
    required this.tolerance,
    required this.maxShots,
    this.shape = false,
  });

  bool get isCustom => id.startsWith(customPrefix);
  static const String customPrefix = 'custom_';

  /// Carry and proximity drills ask for a distance; the others are Hit/Miss.
  bool get isMeasured =>
      measurement == MeasurementType.carry ||
      measurement == MeasurementType.proximity;

  void validate() {
    if (id.trim().isEmpty ||
        !minDistance.isFinite ||
        !maxDistance.isFinite ||
        !tolerance.isFinite ||
        minDistance < 0 ||
        maxDistance < minDistance ||
        tolerance <= 0 ||
        maxShots < 1 ||
        maxShots > 200 ||
        (name != null && name!.trim().isEmpty)) {
      throw ArgumentError('Invalid drill settings');
    }
  }

  Drill copyWith({
    String? name,
    PracticeArea? area,
    MeasurementType? measurement,
    TargetMode? mode,
    double? minDistance,
    double? maxDistance,
    double? tolerance,
    int? maxShots,
  }) =>
      Drill(
        id: id,
        name: name ?? this.name,
        area: area ?? this.area,
        measurement: measurement ?? this.measurement,
        mode: mode ?? this.mode,
        minDistance: minDistance ?? this.minDistance,
        maxDistance: maxDistance ?? this.maxDistance,
        tolerance: tolerance ?? this.tolerance,
        maxShots: maxShots ?? this.maxShots,
        shape: shape,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        if (name != null) 'name': name,
        'area': area.name,
        'measurement': measurement.name,
        'mode': mode.name,
        'minDistance': minDistance,
        'maxDistance': maxDistance,
        'tolerance': tolerance,
        'maxShots': maxShots,
        if (shape) 'shape': true,
      };

  factory Drill.fromJson(Map<String, dynamic> j) => Drill(
        id: j['id'] as String,
        name: j['name'] as String?,
        area: PracticeArea.values.byName(j['area'] as String),
        measurement: MeasurementType.values.byName(j['measurement'] as String),
        mode: TargetMode.values.byName(j['mode'] as String),
        minDistance: (j['minDistance'] as num).toDouble(),
        maxDistance: (j['maxDistance'] as num).toDouble(),
        tolerance: (j['tolerance'] as num).toDouble(),
        maxShots: j['maxShots'] as int,
        shape: j['shape'] as bool? ?? false,
      )..validate();
}
