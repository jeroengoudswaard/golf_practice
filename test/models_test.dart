import 'package:flutter_test/flutter_test.dart';
import 'package:golf_practice/models/club.dart';
import 'package:golf_practice/models/drill.dart';
import 'package:golf_practice/models/practice_shot.dart';
import 'package:golf_practice/models/practice_session.dart';
void main(){
  const d=Drill(id:'chip25',area:PracticeArea.chipping,measurement:MeasurementType.proximity,
    mode:TargetMode.fixed,minDistance:25,maxDistance:25,tolerance:3,maxShots:20);
  final now=DateTime.utc(2026,12,15);
  test('club IDs match strokes_gained',(){expect(GolfClubs.catalog.length,21);expect(GolfClubs.valid('D'),isTrue);expect(GolfClubs.valid('5W'),isTrue);expect(GolfClubs.valid('driver'),isFalse);});
  test('drill JSON round trip',(){expect(Drill.fromJson(d.toJson()).toJson(),d.toJson());});
  test('session and shot JSON round trip',(){
    final shot=PracticeShot(id:'shot1',index:0,clubId:'GW',targetMeters:25,measuredMeters:2.4,success:true,contact:Contact.clean);
    final session=PracticeSession(id:'session1',drill:d,startedAt:now,updatedAt:now,shots:[shot]);
    expect(PracticeSession.fromJson(session.toJson()).toJson(),session.toJson());
  });
  test('invalid settings rejected',(){expect(()=>const Drill(id:'x',area:PracticeArea.wedges,measurement:MeasurementType.carry,mode:TargetMode.fixed,minDistance:100,maxDistance:50,tolerance:5,maxShots:10).validate(),throwsArgumentError);});
}
