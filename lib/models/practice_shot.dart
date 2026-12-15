enum Contact { clean, fat, thin, heel, other }
class PracticeShot {
  final String id, clubId;
  final int index;
  final double targetMeters;
  final double? measuredMeters;
  final bool? success;
  final Contact? contact;
  const PracticeShot({required this.id, required this.index, required this.clubId,
    required this.targetMeters, this.measuredMeters, this.success, this.contact});
  void validate() {
    if (id.isEmpty || index<0 || clubId.isEmpty || !targetMeters.isFinite || targetMeters<0 ||
        (measuredMeters!=null && (!measuredMeters!.isFinite || measuredMeters!<0))) {
      throw ArgumentError('Invalid shot');
    }
  }
  Map<String,dynamic> toJson()=>{'id':id,'index':index,'clubId':clubId,
    'targetMeters':targetMeters,'measuredMeters':measuredMeters,
    'success':success,'contact':contact?.name};
  factory PracticeShot.fromJson(Map<String,dynamic> j)=>PracticeShot(
    id:j['id'] as String,index:j['index'] as int,clubId:j['clubId'] as String,
    targetMeters:(j['targetMeters'] as num).toDouble(),
    measuredMeters:(j['measuredMeters'] as num?)?.toDouble(),
    success:j['success'] as bool?,
    contact:j['contact']==null?null:Contact.values.byName(j['contact'] as String))..validate();
}
