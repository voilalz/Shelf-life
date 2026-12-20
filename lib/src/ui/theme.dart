import 'package:material_ui/material_ui.dart';

import '../domain/effective_date.dart';
import '../domain/item.dart';

const Color shelfSeedColor = Color(0xFF2F6B4F);

ThemeData buildShelfTheme(Brightness brightness) {
  final scheme = ColorScheme.fromSeed(
    seedColor: shelfSeedColor,
    brightness: brightness,
  );
  return ThemeData(
    colorScheme: scheme,
    inputDecorationTheme: const InputDecorationThemeData(
      border: OutlineInputBorder(),
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
    ),
  );
}

/// Background and foreground colours for an urgency, readable in light and
/// dark themes.
(Color, Color) urgencyColors(Urgency urgency, ColorScheme scheme) {
  final dark = scheme.brightness == Brightness.dark;
  switch (urgency) {
    case Urgency.expired:
      return (scheme.errorContainer, scheme.onErrorContainer);
    case Urgency.today:
      return dark
          ? (const Color(0xFF7A2E00), const Color(0xFFFFDBCB))
          : (const Color(0xFFFFDBCB), const Color(0xFF6B2700));
    case Urgency.soon:
      return dark
          ? (const Color(0xFF5C4600), const Color(0xFFFFE08A))
          : (const Color(0xFFFFE08A), const Color(0xFF3F2E00));
    case Urgency.later:
      return (scheme.primaryContainer, scheme.onPrimaryContainer);
    case Urgency.waiting:
    case Urgency.undated:
      return (scheme.surfaceContainerHighest, scheme.onSurfaceVariant);
  }
}

IconData spotIcon(StorageSpot spot) => switch (spot) {
  StorageSpot.fridge => Icons.kitchen,
  StorageSpot.freezer => Icons.ac_unit,
  StorageSpot.pantry => Icons.inventory_2_outlined,
  StorageSpot.bathroom => Icons.bathtub_outlined,
  StorageSpot.medicine => Icons.medication_outlined,
  StorageSpot.other => Icons.category_outlined,
};
