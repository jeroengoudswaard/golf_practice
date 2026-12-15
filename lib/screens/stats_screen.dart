import 'package:flutter/material.dart';
import '../models/drill.dart';
import '../models/drill_catalog.dart';
import '../models/practice_session.dart';
import '../services/practice_stats.dart';

class StatsScreen extends StatelessWidget {
  const StatsScreen({super.key,required this.sessions});
  final List<PracticeSession> sessions;
  @override Widget build(BuildContext context){
    final grouped=PracticeStats.byArea(sessions);
    return Scaffold(appBar:AppBar(title:const Text('Practice stats')),
      body:ListView(padding:const EdgeInsets.all(16),children:[
        const Text('What needs work?',style:TextStyle(fontSize:24,fontWeight:FontWeight.bold)),
        const SizedBox(height:8),const Text('Compare results within each drill. Different drills are not ranked by raw success percentage.',style:TextStyle(fontSize:16)),
        const SizedBox(height:18),
        for(final area in PracticeArea.values) Card(child:Padding(padding:const EdgeInsets.all(12),
          child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text(DrillCatalog.areaName(area),style:const TextStyle(fontSize:20,fontWeight:FontWeight.bold)),
            if(grouped[area]!.isEmpty)const Padding(padding:EdgeInsets.symmetric(vertical:10),child:Text('No practice yet',style:TextStyle(fontSize:16))),
            for(final item in grouped[area]!) Builder(builder:(context){
              final drill=DrillCatalog.drills.where((d)=>d.id==item.drillId).firstOrNull;
              return ListTile(contentPadding:EdgeInsets.zero,title:Text(DrillCatalog.label(item.drillId),style:const TextStyle(fontSize:18)),
                subtitle:Text('${item.shots} shots · ${PracticeStats.insight(item,drill?.measurement??MeasurementType.success)}',style:const TextStyle(fontSize:16)));
            }),
          ]))),
      ]));
  }
}
