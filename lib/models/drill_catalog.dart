import 'drill.dart';

/// Scoring rules only. No swing instruction.
class DrillCatalog {
  static const drills = <Drill>[
    Drill(id:'driver_corridor',area:PracticeArea.driver,measurement:MeasurementType.success,mode:TargetMode.fixed,minDistance:205,maxDistance:205,tolerance:22.5,maxShots:20),
    Drill(id:'driver_shape_call',area:PracticeArea.driver,measurement:MeasurementType.success,mode:TargetMode.random,minDistance:210,maxDistance:210,tolerance:20,maxShots:20,shape:true),
    Drill(id:'driver_shape_ladder',area:PracticeArea.driver,measurement:MeasurementType.success,mode:TargetMode.ladder,minDistance:210,maxDistance:210,tolerance:20,maxShots:20,shape:true),
    Drill(id:'driver_start_line',area:PracticeArea.driver,measurement:MeasurementType.success,mode:TargetMode.fixed,minDistance:210,maxDistance:210,tolerance:10,maxShots:15),
    Drill(id:'woods_corridor',area:PracticeArea.woods,measurement:MeasurementType.success,mode:TargetMode.random,minDistance:175,maxDistance:205,tolerance:20,maxShots:20),
    Drill(id:'woods_carry',area:PracticeArea.woods,measurement:MeasurementType.carry,mode:TargetMode.ladder,minDistance:165,maxDistance:195,tolerance:10,maxShots:15),
    Drill(id:'woods_target',area:PracticeArea.woods,measurement:MeasurementType.success,mode:TargetMode.fixed,minDistance:185,maxDistance:185,tolerance:15,maxShots:20),
    Drill(id:'irons_carry',area:PracticeArea.longIrons,measurement:MeasurementType.carry,mode:TargetMode.ladder,minDistance:140,maxDistance:175,tolerance:10,maxShots:20),
    Drill(id:'irons_gate',area:PracticeArea.longIrons,measurement:MeasurementType.success,mode:TargetMode.fixed,minDistance:160,maxDistance:160,tolerance:12,maxShots:20),
    Drill(id:'irons_shape_call',area:PracticeArea.longIrons,measurement:MeasurementType.success,mode:TargetMode.random,minDistance:160,maxDistance:160,tolerance:12,maxShots:20,shape:true),
    Drill(id:'wedge_random',area:PracticeArea.wedges,measurement:MeasurementType.carry,mode:TargetMode.random,minDistance:30,maxDistance:110,tolerance:5,maxShots:30),
    Drill(id:'wedge_ladder',area:PracticeArea.wedges,measurement:MeasurementType.carry,mode:TargetMode.ladder,minDistance:30,maxDistance:110,tolerance:5,maxShots:18),
    Drill(id:'wedge_three',area:PracticeArea.wedges,measurement:MeasurementType.success,mode:TargetMode.fixed,minDistance:70,maxDistance:70,tolerance:5,maxShots:10),
    Drill(id:'chip_25m',area:PracticeArea.chipping,measurement:MeasurementType.proximity,mode:TargetMode.fixed,minDistance:25,maxDistance:25,tolerance:3,maxShots:20),
    Drill(id:'chip_landing',area:PracticeArea.chipping,measurement:MeasurementType.proximity,mode:TargetMode.random,minDistance:15,maxDistance:25,tolerance:3,maxShots:20),
    Drill(id:'chip_slope',area:PracticeArea.chipping,measurement:MeasurementType.proximity,mode:TargetMode.fixed,minDistance:20,maxDistance:20,tolerance:3,maxShots:20),
    Drill(id:'putt_lag',area:PracticeArea.putting,measurement:MeasurementType.proximity,mode:TargetMode.ladder,minDistance:10,maxDistance:15,tolerance:1,maxShots:18),
    Drill(id:'putt_pressure',area:PracticeArea.putting,measurement:MeasurementType.make,mode:TargetMode.random,minDistance:2,maxDistance:3,tolerance:0.1,maxShots:20),
    Drill(id:'putt_random',area:PracticeArea.putting,measurement:MeasurementType.proximity,mode:TargetMode.random,minDistance:5,maxDistance:15,tolerance:1,maxShots:20),
  ];
  static Drill byId(String id) => drills.firstWhere((d)=>d.id==id);
  static String areaName(PracticeArea area) => switch(area) {
    PracticeArea.driver=>'Driver', PracticeArea.woods=>'Woods',
    PracticeArea.longIrons=>'Long irons', PracticeArea.wedges=>'Wedges',
    PracticeArea.chipping=>'Chipping', PracticeArea.putting=>'Putting'};
  static String label(String id) => id.replaceAll('_',' ').split(' ').map((s)=>s.isEmpty?s:'${s[0].toUpperCase()}${s.substring(1)}').join(' ');
}
