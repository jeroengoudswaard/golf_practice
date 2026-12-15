import 'package:flutter/material.dart';
import '../models/drill.dart';
import '../models/drill_catalog.dart';

class LibraryScreen extends StatelessWidget {
  const LibraryScreen({super.key,required this.onSelect});
  final ValueChanged<Drill> onSelect;
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('Drill library')),
    body:ListView(children:[for(final area in PracticeArea.values)
      ExpansionTile(title:Text(DrillCatalog.areaName(area),style:const TextStyle(fontSize:20,fontWeight:FontWeight.w600)),
        children:[for(final d in DrillCatalog.drills.where((d)=>d.area==area))
          ListTile(minVerticalPadding:14,title:Text(DrillCatalog.label(d.id),style:const TextStyle(fontSize:18)),
            subtitle:Text('${d.minDistance.toStringAsFixed(0)}–${d.maxDistance.toStringAsFixed(0)} m · ${d.maxShots} shots · ${d.mode.name}',style:const TextStyle(fontSize:16)),
            trailing:const Icon(Icons.arrow_forward_ios),onTap:()=>onSelect(d))])]),
  );
}
