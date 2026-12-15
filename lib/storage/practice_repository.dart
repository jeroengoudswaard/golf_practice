import 'dart:async';
import 'dart:convert';
import '../models/practice_session.dart';
import '../models/practice_shot.dart';
import 'storage_backend.dart';
class PracticeRepository {
  final StorageBackend backend;
  Future<void> _queue=Future.value();
  PracticeRepository(this.backend);
  List<PracticeSession> _decode(String? raw) {
    if(raw==null)return [];
    final j=jsonDecode(raw);
    if(j is! Map || j['version']!=1 || j['sessions'] is! List)throw const FormatException('Invalid storage envelope');
    final list=(j['sessions'] as List).map((e)=>PracticeSession.fromJson(Map<String,dynamic>.from(e as Map))).toList();
    if(list.map((s)=>s.id).toSet().length!=list.length)throw const FormatException('Duplicate session IDs');
    return list;
  }
  Future<List<PracticeSession>> load() async {
    final raw=await backend.read();
    try{return _decode(raw);}catch(e){
      final backup=await backend.readBackup();
      if(backup==null)rethrow;
      return _decode(backup);
    }
  }
  Future<void> _write(List<PracticeSession> sessions) async {
    final payload=jsonEncode({'version':1,'sessions':sessions.map((s)=>s.toJson()).toList()});
    await backend.write(payload);
  }
  // Serializes read-modify-write calls and propagates failures to the caller.
  Future<T> _exclusive<T>(Future<T> Function() action) {
    final completer=Completer<T>();
    _queue=_queue.then((_) async {
      try{completer.complete(await action());}
      catch(e,st){completer.completeError(e,st);}
    });
    return completer.future;
  }
  Future<void> upsert(PracticeSession session) => _exclusive(() async {
    session.validate();final list=await load();
    final index=list.indexWhere((s)=>s.id==session.id);
    if(index>=0){
      if(session.revision<list[index].revision)throw StateError('Stale session revision');
      list[index]=session;
    }else{list.add(session);}
    await _write(list);
  });
  Future<PracticeSession> addShot(String sessionId,PracticeShot shot,{DateTime? now})=>_exclusive(() async {
    final list=await load();final i=list.indexWhere((s)=>s.id==sessionId);
    if(i<0)throw StateError('Session not found');
    final s=list[i];if(s.deleted || s.status.name!='inProgress')throw StateError('Session not active');
    if(s.shots.length>=s.drill.maxShots)throw StateError('Shot limit reached');
    if(s.shots.any((x)=>x.id==shot.id))throw StateError('Duplicate shot ID');
    final updated=s.withShot(shot,now??DateTime.now().toUtc());updated.validate();
    list[i]=updated;await _write(list);return updated;
  });
  Future<void> finish(String id,{DateTime? now})=>_exclusive(() async {
    final list=await load();final i=list.indexWhere((s)=>s.id==id);
    if(i<0)throw StateError('Session not found');
    if(list[i].deleted)throw StateError('Session deleted');
    list[i]=list[i].finish(now??DateTime.now().toUtc());await _write(list);
  });
  Future<void> delete(String id,{DateTime? now})=>_exclusive(() async {
    final list=await load();final i=list.indexWhere((s)=>s.id==id);
    if(i<0)throw StateError('Session not found');
    list[i]=list[i].softDelete(now??DateTime.now().toUtc());await _write(list);
  });
}
