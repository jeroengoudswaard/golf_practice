import 'drill.dart';
import 'practice_shot.dart';
enum SessionStatus { inProgress, completed }
class PracticeSession {
  final String id;
  final Drill drill;
  final DateTime startedAt, updatedAt;
  final DateTime? completedAt;
  final SessionStatus status;
  final bool deleted;
  final int revision;
  final List<PracticeShot> shots;
  const PracticeSession({required this.id, required this.drill, required this.startedAt,
    required this.updatedAt, this.completedAt, this.status=SessionStatus.inProgress,
    this.deleted=false, this.revision=0, this.shots=const []});
  void validate() {
    if (id.isEmpty || revision<0 || shots.length>drill.maxShots ||
        shots.map((s)=>s.id).toSet().length!=shots.length ||
        (status==SessionStatus.completed && completedAt==null)) {
      throw ArgumentError('Invalid session');
    }
    drill.validate();
    for(final shot in shots){shot.validate();}
  }
  PracticeSession withShot(PracticeShot shot, DateTime now) => PracticeSession(
    id:id,drill:drill,startedAt:startedAt,updatedAt:now,completedAt:completedAt,
    status:status,deleted:deleted,revision:revision+1,shots:[...shots,shot]);
  PracticeSession finish(DateTime now)=>PracticeSession(id:id,drill:drill,
    startedAt:startedAt,updatedAt:now,completedAt:now,
    status:SessionStatus.completed,deleted:deleted,revision:revision+1,shots:shots);
  PracticeSession softDelete(DateTime now)=>PracticeSession(id:id,drill:drill,
    startedAt:startedAt,updatedAt:now,completedAt:completedAt,status:status,
    deleted:true,revision:revision+1,shots:shots);
  Map<String,dynamic> toJson()=>{'id':id,'drill':drill.toJson(),
    'startedAt':startedAt.toUtc().toIso8601String(),
    'updatedAt':updatedAt.toUtc().toIso8601String(),
    'completedAt':completedAt?.toUtc().toIso8601String(),
    'status':status.name,'deleted':deleted,'revision':revision,
    'shots':shots.map((s)=>s.toJson()).toList()};
  factory PracticeSession.fromJson(Map<String,dynamic> j)=>PracticeSession(
    id:j['id'] as String,drill:Drill.fromJson(Map<String,dynamic>.from(j['drill'] as Map)),
    startedAt:DateTime.parse(j['startedAt'] as String),
    updatedAt:DateTime.parse(j['updatedAt'] as String),
    completedAt:j['completedAt']==null?null:DateTime.parse(j['completedAt'] as String),
    status:SessionStatus.values.byName(j['status'] as String),
    deleted:j['deleted'] as bool? ?? false,revision:j['revision'] as int? ?? 0,
    shots:(j['shots'] as List).map((e)=>PracticeShot.fromJson(Map<String,dynamic>.from(e as Map))).toList())..validate();
}
