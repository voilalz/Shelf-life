import 'package:material_ui/material_ui.dart';

import 'src/app.dart';
import 'src/data/shelf_store.dart';
import 'src/domain/settings.dart';
import 'src/l10n/localizations.dart';
import 'src/services/notification_service.dart';
import 'src/services/ocr_service.dart';
import 'src/state/shelf_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final dispatcher = WidgetsBinding.instance.platformDispatcher;
  final locale = dispatcher.locale;
  final controller = ShelfController(
    store: await FileShelfStore.open(),
    notifier: LocalDigestNotifier(),
    systemLanguage: languageForLocales(dispatcher.locales),
  );
  runApp(ShelfLifeApp(controller: controller, scanner: MlKitLabelScanner()));
  // The date order follows the phone's region, not the app's language:
  // what matters is where the labels were printed.
  await controller.load(
    defaultDateOrder: DateOrder.forLocale(
      locale.languageCode,
      locale.countryCode,
    ),
  );
}
