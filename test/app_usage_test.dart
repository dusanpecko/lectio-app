import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:lectio_divina/services/app_activity_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

// 11.3.1: denné súčty [popredie, počúvanie, čítanie lectia, počúvanie lectia].
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  String day(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  final today = day(DateTime.now());

  Future<List<int>> stored() async {
    final prefs = await SharedPreferences.getInstance();
    final m =
        jsonDecode(prefs.getString('app_usage_v1')!) as Map<String, dynamic>;
    return (m[today] as List).cast<int>();
  }

  test('audio lectia sa ráta do počúvania aj do počúvania lectia', () async {
    SharedPreferences.setMockInitialValues({});
    await AppActivityService.instance.addListenSeconds(40, lectio: true);
    await AppActivityService.instance.addListenSeconds(25); // Biblia, ruženec…
    expect(await stored(), [0, 65, 0, 40]);
  });

  test('starý záznam (11.2.5–11.3.0, len 2 čísla) sa doplní nulami', () async {
    SharedPreferences.setMockInitialValues({
      'app_usage_v1': jsonEncode({
        today: [120, 300],
      }),
    });
    await AppActivityService.instance.addListenSeconds(10, lectio: true);
    expect(await stored(), [120, 310, 0, 10]);
  });

  test('záznamy staršie ako 7 dní sa zmažú', () async {
    final old = day(DateTime.now().subtract(const Duration(days: 9)));
    SharedPreferences.setMockInitialValues({
      'app_usage_v1': jsonEncode({
        old: [1, 1, 1, 1],
      }),
    });
    await AppActivityService.instance.addListenSeconds(5);
    final prefs = await SharedPreferences.getInstance();
    final m =
        jsonDecode(prefs.getString('app_usage_v1')!) as Map<String, dynamic>;
    expect(m.keys, [today]);
  });
}
