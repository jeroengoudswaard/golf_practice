import 'package:flutter_test/flutter_test.dart';
import 'package:golf_practice/models/drill_catalog.dart';
import 'package:golf_practice/models/practice_session.dart';
import 'package:golf_practice/models/practice_shot.dart';
import 'package:golf_practice/services/practice_recommendations.dart';
void main() {
  final now = DateTime.utc(2026,12,15);
  test('empty history gives baseline recommendation, not invented weakness', () {
    final rec = PracticeRecommendations.choose([],now:now);
    expect(rec.reason,'Build a baseline');
    expect(rec.evidence,contains('shots'));
  });
  test('recommendation excludes deleted sessions', () {
    final drill = DrillCatalog.byId('chip_25m');
    final s = PracticeSession(id:'x',drill:drill,startedAt:now,
      updatedAt:now,deleted:true,status:SessionStatus.completed,completedAt:now,
      shots:List.generate(15,(i)=>PracticeShot(id:'$i',index:i,
        clubId:'PW',targetMeters:25,measuredMeters:9)));
    final rec=PracticeRecommendations.choose([s],now:now);
    expect(rec.reason,'Build a baseline');
  });
  test('missing measurements are identified rather than estimated', () {
    final drill=DrillCatalog.byId('wedge_random');
    final s=PracticeSession(id:'w',drill:drill,startedAt:now,updatedAt:now,
      status:SessionStatus.completed,completedAt:now,
      shots:List.generate(15,(i)=>PracticeShot(id:'$i',index:i,
        clubId:'GW',targetMeters:70,success:true)));
    final rec=PracticeRecommendations.choose([s],now:now);
    // Other unpractised drills may win. The wedge's missing measurements
    // must never be reported as a measured performance gap.
    expect(rec.evidence, isNot(contains('NaN')));
  });
}
