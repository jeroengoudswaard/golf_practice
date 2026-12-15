import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:golf_practice/models/drill.dart';
import 'package:golf_practice/models/practice_session.dart';
import 'package:golf_practice/models/practice_shot.dart';
import 'package:golf_practice/storage/memory_backend.dart';
import 'package:golf_practice/storage/practice_repository.dart';
void main(){
  final now=DateTime.utc(2026,12,15);
  const drill=Drill(id:'wedge',area:PracticeArea.wedges,measurement:MeasurementType.carry,
    mode:TargetMode.random,minDistance:30,maxDistance:110,tolerance:5,maxShots:30);
  PracticeSession session(String id)=>PracticeSession(id:id,drill:drill,startedAt:now,updatedAt:now);
  PracticeShot shot(int i)=>PracticeShot(id:'shot$i',index:i,clubId:'GW',targetMeters:70,measuredMeters:71,success:true);
  test('save, reopen and resume after each shot',() async {
    final b=MemoryBackend(),r=PracticeRepository(b);await r.upsert(session('a'));
    await r.addShot('a',shot(0));await r.addShot('a',shot(1));
    final reopened=PracticeRepository(b);expect((await reopened.load()).single.shots.length,2);
    await reopened.finish('a');expect((await reopened.load()).single.status,SessionStatus.completed);
  });
  test('concurrent shot writes serialized without loss',() async {
    final r=PracticeRepository(MemoryBackend());await r.upsert(session('a'));
    await Future.wait(List.generate(20,(i)=>r.addShot('a',shot(i))));
    expect((await r.load()).single.shots.length,20);
  });
  test('failed write reported and previous data intact',() async {
    final b=MemoryBackend(),r=PracticeRepository(b);await r.upsert(session('a'));
    b.failWrites=true;await expectLater(r.addShot('a',shot(0)),throwsStateError);
    b.failWrites=false;expect((await r.load()).single.shots,isEmpty);
  });
  test('corrupted main recovers valid backup',() async {
    final b=MemoryBackend(),r=PracticeRepository(b);await r.upsert(session('a'));
    await r.upsert(session('b'));b.current='not json';
    final restored=await r.load();expect(restored.map((x)=>x.id),['a']);
  });
  test('soft deletion persists and blocks future shots',() async {
    final r=PracticeRepository(MemoryBackend());await r.upsert(session('a'));await r.delete('a');
    expect((await r.load()).single.deleted,isTrue);
    await expectLater(r.addShot('a',shot(0)),throwsStateError);
  });
  test('shot limit enforced',() async {
    final r=PracticeRepository(MemoryBackend());await r.upsert(session('a'));
    for(var i=0;i<30;i++){await r.addShot('a',shot(i));}
    await expectLater(r.addShot('a',shot(31)),throwsStateError);
  });
  test('duplicate session IDs are not created',() async {
    final r=PracticeRepository(MemoryBackend());await r.upsert(session('a'));await r.upsert(session('a'));
    expect((await r.load()).length,1);
  });
  test('invalid envelope fails visibly',() async {
    final b=MemoryBackend()..current=jsonEncode({'version':2,'sessions':[]});
    await expectLater(PracticeRepository(b).load(),throwsFormatException);
  });
}
