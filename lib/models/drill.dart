enum PracticeArea { driver, woods, longIrons, wedges, chipping, putting }
enum MeasurementType { success, carry, proximity, make }
enum TargetMode { random, ladder, fixed }

class Drill {
  final String id;
  final PracticeArea area;
  final MeasurementType measurement;
  final TargetMode mode;
  final double minDistance, maxDistance, tolerance;
  final int maxShots;
  const Drill({required this.id, required this.area, required this.measurement,
    required this.mode, required this.minDistance, required this.maxDistance,
    required this.tolerance, required this.maxShots});
  void validate() {
    if (id.trim().isEmpty || !minDistance.isFinite || !maxDistance.isFinite ||
        !tolerance.isFinite || minDistance < 0 || maxDistance < minDistance ||
        tolerance <= 0 || maxShots < 1 || maxShots > 200) {
      throw ArgumentError('Invalid drill settings');
    }
  }
  Map<String,dynamic> toJson() => {'id':id,'area':area.name,'measurement':measurement.name,
    'mode':mode.name,'minDistance':minDistance,'maxDistance':maxDistance,
    'tolerance':tolerance,'maxShots':maxShots};
  factory Drill.fromJson(Map<String,dynamic> j) => Drill(
    id:j['id'] as String, area:PracticeArea.values.byName(j['area'] as String),
    measurement:MeasurementType.values.byName(j['measurement'] as String),
    mode:TargetMode.values.byName(j['mode'] as String),
    minDistance:(j['minDistance'] as num).toDouble(),
    maxDistance:(j['maxDistance'] as num).toDouble(),
    tolerance:(j['tolerance'] as num).toDouble(), maxShots:j['maxShots'] as int)..validate();
}
