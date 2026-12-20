import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelf_life/src/app.dart';
import 'package:shelf_life/src/data/shelf_store.dart';
import 'package:shelf_life/src/services/notification_service.dart';
import 'package:shelf_life/src/services/ocr_service.dart';
import 'package:shelf_life/src/state/shelf_controller.dart';

void main() {
  testWidgets('add an item by typing its label', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);

    final store = MemoryShelfStore();
    final controller = ShelfController(
      store: store,
      notifier: FakeDigestNotifier(),
      clock: () => DateTime(2026, 12, 20, 10),
    );
    await controller.load();
    await tester.pumpWidget(
      ShelfLifeApp(controller: controller, scanner: FakeLabelScanner(null)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Your shelf is empty'), findsOneWidget);
    await tester.tap(find.text('Type it in instead'));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextField, 'Name'), 'Milk');
    await tester.enterText(
      find.widgetWithText(TextField, 'What the label says'),
      'Use by 24/12/2026',
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(find.text('Use by Dec 24'), findsOneWidget);
    expect(find.text('Good until Thu, Dec 24'), findsOneWidget);

    await tester.tap(find.text('Save item'));
    await tester.pumpAndSettle();

    expect(store.snapshot.items.single.name, 'Milk');
    expect(find.text('Milk'), findsOneWidget);
    expect(find.textContaining('Within a week'), findsOneWidget);
  });

  testWidgets('a scanned label fills in the rules', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);

    final controller = ShelfController(
      store: MemoryShelfStore(),
      notifier: FakeDigestNotifier(),
      clock: () => DateTime(2026, 12, 20, 10),
    );
    await controller.load();
    await tester.pumpWidget(
      ShelfLifeApp(
        controller: controller,
        scanner: FakeLabelScanner('生产日期：2026年06月01日\n保质期：12个月'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Scan a label'));
    await tester.pumpAndSettle();

    expect(find.text('Made Jun 1, keeps 12 months'), findsOneWidget);
    expect(find.text('Good until Mon, May 31, 2027'), findsOneWidget);
  });
}
