class GolfClubs {
  static const catalog = <String>['D','3W','5W','7W','2H','3H','4H','5H','2i','3i','4i','5i','6i','7i','8i','9i','PW','GW','SW','LW','P'];
  static const defaultBag = <String>['D','3W','4H','5i','6i','7i','8i','9i','PW','GW','SW','LW','P'];
  static bool valid(String id) => catalog.contains(id);
}
