import 'package:flutter_test/flutter_test.dart';
import 'package:golf_practice/models/drill.dart';
import 'package:golf_practice/models/drill_catalog.dart';
import 'package:golf_practice/models/practice_session.dart';
import 'package:golf_practice/models/practice_shot.dart';
import 'package:golf_practice/services/practice_stats.dart';
void main(){
  final now=DateTime.utc(2026,12,15);
  test('library: 3 valid drills per area, 4 for the driver (two shape drills)',(){
    expect(DrillCatalog.drills.length,19);
    for(final area in PracticeArea.values){
      expect(DrillCatalog.drills.where((d)=>d.area==area).length,
          area==PracticeArea.driver?4:3);
    }
    for(final d in DrillCatalog.drills){d.validate();}
    expect(DrillCatalog.drills.map((d)=>d.id).toSet().length,19);
  });
  test('chipping proximity is mean remaining distance, not carry error',(){
    final d=DrillCatalog.byId('chip_25m');
    final shots=[2.0,3.0,4.0].asMap().entries.map((e)=>PracticeShot(
      id:'${e.key}',index:e.key,clubId:'PW',targetMeters:25,measuredMeters:e.value)).toList();
    final s=PracticeSession(id:'s',drill:d,startedAt:now,updatedAt:now,shots:shots);
    final result=PracticeStats.forDrill([s],d.id);
    expect(result.meanLeaveMeters,3);
    expect(result.meanErrorMeters,isNull);
    expect(result.successRate,isNull);
  });
  test('wedge carry error uses absolute target difference',(){
    final d=DrillCatalog.byId('wedge_random');
    final s=PracticeSession(id:'w',drill:d,startedAt:now,updatedAt:now,shots:[
      const PracticeShot(id:'1',index:0,clubId:'GW',targetMeters:70,measuredMeters:65,success:false),
      const PracticeShot(id:'2',index:1,clubId:'GW',targetMeters:70,measuredMeters:73,success:true)]);
    final result=PracticeStats.forDrill([s],d.id);
    expect(result.meanErrorMeters,4);
    expect(result.successRate,.5);
  });
  test('deleted sessions excluded',(){
    final d=DrillCatalog.byId('driver_corridor');
    final s=PracticeSession(id:'x',drill:d,startedAt:now,updatedAt:now,deleted:true,
      shots:[const PracticeShot(id:'1',index:0,clubId:'D',targetMeters:205,success:false)]);
    expect(PracticeStats.forDrill([s],d.id).shots,0);
  });
  test('small samples do not imply reliable insight',(){
    final d=DrillCatalog.byId('driver_corridor');
    final s=PracticeSession(id:'x',drill:d,startedAt:now,updatedAt:now,
      shots:[const PracticeShot(id:'1',index:0,clubId:'D',targetMeters:205,success:false)]);
    final result=PracticeStats.forDrill([s],d.id);
    expect(result.enoughData,isFalse);
    expect(PracticeStats.insight(result,d.measurement),contains('12 shots'));
  });
}
