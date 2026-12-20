import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../state/shelf_controller.dart';
import 'widgets.dart';

/// Saves the whole shelf as a JSON file wherever the user picks.
Future<void> exportBackup(BuildContext context, ShelfController controller) async {
  final bytes = Uint8List.fromList(utf8.encode(controller.exportBackup()));
  try {
    final saved = await FilePicker.saveFile(
      fileName: 'shelf-life-backup-${controller.today.toIso()}.json',
      bytes: bytes,
      mimeType: 'application/json',
      dialogTitle: 'Save Shelf-life backup',
    );
    if (saved != null && context.mounted) {
      showMessage(context, 'Backup saved');
    }
  } on Exception catch (error) {
    if (context.mounted) showMessage(context, 'Could not save the backup: $error');
  }
}

enum _ImportMode { merge, replace }

Future<String?> _pickBackupText(BuildContext context) async {
  try {
    final file = await FilePicker.pickFile(
      dialogTitle: 'Choose a Shelf-life backup',
    );
    if (file == null) return null;
    return utf8.decode(await file.readAsBytes(), allowMalformed: true);
  } on Exception catch (error) {
    if (context.mounted) showMessage(context, 'Could not open the file: $error');
    return null;
  }
}

/// Reads a backup file and merges it into, or replaces, the shelf.
Future<void> importBackup(BuildContext context, ShelfController controller) async {
  final text = await _pickBackupText(context);
  if (text == null || !context.mounted) return;

  final mode = await showDialog<_ImportMode>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Import backup'),
      content: const Text(
        'Merge adds the backup to what is here, keeping the newer copy of '
        'any item in both. Replace swaps your shelf and settings for the '
        'backup.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(_ImportMode.replace),
          child: const Text('Replace'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(_ImportMode.merge),
          child: const Text('Merge'),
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
          ? 'Restored ${summary.added} items from the backup'
          : 'Added ${summary.added} items and updated ${summary.updated}',
    );
  } on FormatException catch (error) {
    if (context.mounted) showMessage(context, error.message);
  }
}
