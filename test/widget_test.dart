import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:game_tracker/controllers/library_controller.dart';
import 'package:game_tracker/main.dart';
import 'package:game_tracker/services/storage_service.dart';

void main() {
  testWidgets('应用启动冒烟测试', (WidgetTester tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await Get.putAsync<StorageService>(() => StorageService().init());
    Get.put(LibraryController());
    await tester.pumpWidget(const GameTrackerApp());
    await tester.pumpAndSettle();
    expect(find.text('游记'), findsOneWidget);
  });
}
