import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../data/shelf_store.dart';
import '../l10n/localizations.dart';
import '../state/shelf_controller.dart';
import 'widgets.dart';

/// Saves the whole shelf as a JSON file wherever the user picks.
Future<void> exportBackup(BuildContext context, ShelfController controller) async {
  final s = context.strings;
  final bytes = Uint8List.fromList(utf8.encode(controller.exportBackup()));
  try {
    final saved = await FilePicker.saveFile(
      fileName: 'shelf-life-backup-${controller.today.toIso()}.json',
      bytes: bytes,
      mimeType: 'application/json',
      dialogTitle: s.saveBackupDialogTitle,
    );
    if (saved != null && context.mounted) {
      showMessage(context, s.backupSaved);
    }
  } on Exception catch (error) {
    if (context.mounted) showMessage(context, s.couldNotSaveBackup('$error'));
  }
}

enum _ImportMode { merge, replace }

Future<String?> _pickBackupText(BuildContext context) async {
  final s = context.strings;
  try {
    final file = await FilePicker.pickFile(
      dialogTitle: s.chooseBackupDialogTitle,
    );
    if (file == null) return null;
    return utf8.decode(await file.readAsBytes(), allowMalformed: true);
  } on Exception catch (error) {
    if (context.mounted) showMessage(context, s.couldNotOpenFile('$error'));
    return null;
  }
}

/// Reads a backup file and merges it into, or replaces, the shelf.
Future<void> importBackup(BuildContext context, ShelfController controller) async {
  final text = await _pickBackupText(context);
  if (text == null || !context.mounted) return;
  final s = context.strings;

  final mode = await showDialog<_ImportMode>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(s.importBackupTitle),
      content: Text(s.importBackupExplainer),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: Text(s.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(_ImportMode.replace),
          child: Text(s.replace),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(_ImportMode.merge),
          child: Text(s.merge),
        ),
      ],
    ),
  );
  if (mode == null || !context.mounted) return;

  try {
    final summary = await controller.importBackup(
      text,
      replace: mode == _ImportMode.replace,
    );
    if (!context.mounted) return;
    showMessage(
      context,
      mode == _ImportMode.replace
          ? s.restoredItems(summary.added)
          : s.mergedItems(summary.added, summary.updated),
    );
  } on BackupFormatException catch (error) {
    if (context.mounted) showMessage(context, s.backupProblem(error.problem));
  } on FormatException catch (error) {
    if (context.mounted) showMessage(context, error.message);
  }
}
