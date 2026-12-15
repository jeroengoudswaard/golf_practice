import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:golf_practice/services/storage_choice.dart';
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test('first run has no storage selection', () async {
    expect(await StorageChoiceService().load(), isNull);
  });
  test('local selection persists', () async {
    final service = StorageChoiceService();
    await service.save(StorageChoice.local);
    expect(await StorageChoiceService().load(), StorageChoice.local);
  });
  test('cloud selection persists independently of strokes gained', () async {
    final service = StorageChoiceService();
    await service.save(StorageChoice.google);
    expect(await service.load(), StorageChoice.google);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('opslag_modus_v1'), isNull);
  });
}
