/// Club IDs shared with the strokes_gained app (ClubService.catalogus,
/// ClubService.standaardBag). Do not rename IDs: they are stored in every
/// practice shot and in the bag.
class GolfClubs {
  const GolfClubs._();

  /// Full catalogue, long to short. Same order as strokes_gained.
  static const List<String> catalog = <String>[
    'D', '3W', '5W', '7W',
    '2H', '3H', '4H', '5H',
    '2i', '3i', '4i', '5i', '6i', '7i', '8i', '9i',
    'PW', 'GW', 'SW', 'LW', 'P',
  ];

  /// Default bag (13 clubs) until the user edits it.
  static const List<String> defaultBag = <String>[
    'D', '3W', '4H', '5i', '6i', '7i', '8i', '9i', 'PW', 'GW', 'SW', 'LW', 'P',
  ];

  /// Groups for the bag editor. Flattened, they equal [catalog].
  static const Map<String, List<String>> groups = <String, List<String>>{
    'Driver and woods': <String>['D', '3W', '5W', '7W'],
    'Hybrids': <String>['2H', '3H', '4H', '5H'],
    'Irons': <String>['2i', '3i', '4i', '5i', '6i', '7i', '8i', '9i'],
    'Wedges': <String>['PW', 'GW', 'SW', 'LW'],
    'Putter': <String>['P'],
  };

  static bool valid(String id) => catalog.contains(id);

  /// Valid IDs only, in catalogue order, without duplicates.
  static List<String> ordered(Iterable<String> ids) {
    final wanted = ids.toSet();
    return catalog.where(wanted.contains).toList();
  }

  static String label(String id) {
    switch (id) {
      case 'D':
        return 'Driver';
      case '3W':
      case '5W':
      case '7W':
        return '${id[0]} wood';
      case '2H':
      case '3H':
      case '4H':
      case '5H':
        return '${id[0]}-hybrid';
      case 'PW':
      case 'GW':
      case 'SW':
      case 'LW':
        return id;
      case 'P':
        return 'Putter';
      default:
        return '${id[0]} iron';
    }
  }
}
