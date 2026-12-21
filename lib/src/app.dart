import 'package:material_ui/material_ui.dart';

import 'l10n/localizations.dart';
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
  final ThemeData _lightTheme = buildShelfTheme(Brightness.light);
  final ThemeData _darkTheme = buildShelfTheme(Brightness.dark);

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

  /// The phone's language list changed. This matters while the language
  /// setting follows the phone.
  @override
  void didChangeLocales(List<Locale>? locales) {
    widget.controller.systemLanguageChanged(
      languageForLocales(
        locales ?? WidgetsBinding.instance.platformDispatcher.locales,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      controller: widget.controller,
      scanner: widget.scanner,
      // Rebuilt when the language setting changes. The locale is always set
      // explicitly, so the screens and the notifications, which the
      // controller words, are in the same language.
      child: ListenableBuilder(
        listenable: widget.controller,
        builder: (context, _) => MaterialApp(
          title: 'Shelf-life',
          debugShowCheckedModeBanner: false,
          theme: _lightTheme,
          darkTheme: _darkTheme,
          locale: widget.controller.displayLanguage.locale,
          supportedLocales: supportedLocales,
          localizationsDelegates: localizationsDelegates,
          home: const HomePage(),
        ),
      ),
    );
  }
}
