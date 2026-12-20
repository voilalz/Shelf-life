import 'package:material_ui/material_ui.dart';

import 'services/ocr_service.dart';
import 'state/shelf_controller.dart';
import 'ui/home_page.dart';
import 'ui/theme.dart';

/// Makes the controller and scanner available below it, and rebuilds the
/// widgets that read it whenever the shelf changes.
class AppScope extends InheritedNotifier<ShelfController> {
  const AppScope({
    super.key,
    required ShelfController controller,
    required this.scanner,
    required super.child,
  }) : super(notifier: controller);

  final LabelScanner scanner;

  ShelfController get controller => notifier!;

  /// Subscribes [context] to changes.
  static AppScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'No AppScope above this context.');
    return scope!;
  }

  /// Reads without subscribing, for callbacks.
  static AppScope read(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'No AppScope above this context.');
    return scope!;
  }
}

class ShelfLifeApp extends StatefulWidget {
  const ShelfLifeApp({
    super.key,
    required this.controller,
    required this.scanner,
  });

  final ShelfController controller;
  final LabelScanner scanner;

  @override
  State<ShelfLifeApp> createState() => _ShelfLifeAppState();
}

class _ShelfLifeAppState extends State<ShelfLifeApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) widget.controller.onResumed();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      controller: widget.controller,
      scanner: widget.scanner,
      child: MaterialApp(
        title: 'Shelf-life',
        debugShowCheckedModeBanner: false,
        theme: buildShelfTheme(Brightness.light),
        darkTheme: buildShelfTheme(Brightness.dark),
        home: const HomePage(),
      ),
    );
  }
}
