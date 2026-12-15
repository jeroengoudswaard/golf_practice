import '../models/drill.dart';
import '../models/practice_session.dart';
import '../models/practice_shot.dart';

class DrillStats {
  final String drillId;
  final int sessions, shots, measured, contactErrors;
  final double? successRate, meanErrorMeters, meanLeaveMeters;
  final DateTime? lastPractised;
  const DrillStats({required this.drillId,required this.sessions,required this.shots,
    required this.measured,required this.contactErrors,this.successRate,
    this.meanErrorMeters,this.meanLeaveMeters,this.lastPractised});
  bool get enoughData => shots>=12;
}
class PracticeStats {
  static DrillStats forDrill(Iterable<PracticeSession> all, String drillId) {
    final sessions=all.where((s)=>!s.deleted && s.drill.id==drillId).toList();
    final shots=sessions.expand((s)=>s.shots).toList();
    final drill=sessions.isEmpty?null:sessions.first.drill;
    final outcomes=shots.where((s)=>s.success!=null).toList();
    final measured=shots.where((s)=>s.measuredMeters!=null).toList();
    double? error,leave;
    if(measured.isNotEmpty && drill!=null) {
      if(drill.measurement==MeasurementType.carry) {
        error=measured.map((s)=>(s.measuredMeters!-s.targetMeters).abs()).reduce((a,b)=>a+b)/measured.length;
      } else if(drill.measurement==MeasurementType.proximity) {
        leave=measured.map((s)=>s.measuredMeters!).reduce((a,b)=>a+b)/measured.length;
      }
    }
    final dates=sessions.map((s)=>s.updatedAt).toList()..sort();
    return DrillStats(drillId:drillId,sessions:sessions.length,shots:shots.length,
      measured:measured.length,contactErrors:shots.where((s)=>s.contact==Contact.fat||s.contact==Contact.thin||s.contact==Contact.heel).length,
      successRate:outcomes.isEmpty?null:outcomes.where((s)=>s.success==true).length/outcomes.length,
      meanErrorMeters:error,meanLeaveMeters:leave,
      lastPractised:dates.isEmpty?null:dates.last);
  }
  static Map<PracticeArea,List<DrillStats>> byArea(Iterable<PracticeSession> all) {
    final ids=all.where((s)=>!s.deleted).map((s)=>s.drill.id).toSet();
    return {for(final area in PracticeArea.values)
      area:[for(final id in ids)
        if(all.any((s)=>!s.deleted && s.drill.id==id && s.drill.area==area)) forDrill(all,id)]};
  }
  static String insight(DrillStats s,MeasurementType type) {
    if(s.shots==0)return 'Not practised yet';
    if(!s.enoughData)return 'Collect at least 12 shots before judging performance';
    if(type==MeasurementType.proximity && s.meanLeaveMeters!=null)return 'Average leave: ${s.meanLeaveMeters!.toStringAsFixed(1)} m';
    if(type==MeasurementType.carry && s.meanErrorMeters!=null)return 'Average carry error: ${s.meanErrorMeters!.toStringAsFixed(1)} m';
    if(s.successRate!=null)return 'Success: ${(s.successRate!*100).round()}%';
    return 'Record measured outcomes to see progress';
  }
}
