import 'package:material_ui/material_ui.dart';

import 'src/app.dart';
import 'src/data/shelf_store.dart';
import 'src/domain/settings.dart';
import 'src/services/notification_service.dart';
import 'src/services/ocr_service.dart';
import 'src/state/shelf_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final locale = WidgetsBinding.instance.platformDispatcher.locale;
  final controller = ShelfController(
    store: await FileShelfStore.open(),
    notifier: LocalDigestNotifier(),
  );
  runApp(ShelfLifeApp(controller: controller, scanner: MlKitLabelScanner()));
  await controller.load(
    defaultDateOrder: DateOrder.forLocale(
      locale.languageCode,
      locale.countryCode,
    ),
  );
}
