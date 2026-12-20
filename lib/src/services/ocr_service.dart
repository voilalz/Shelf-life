import 'dart:io';

import 'package:flutter/services.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';

enum ScanSource { camera, gallery }

/// Reads the text on a label from a photo.
abstract class LabelScanner {
  /// The text found in the photo, which may be empty, or null if the user
  /// backed out without taking or picking one.
  Future<String?> scan(ScanSource source);
}

/// On-device OCR with ML Kit. Photos never leave the phone.
class MlKitLabelScanner implements LabelScanner {
  final ImagePicker _picker = ImagePicker();

  @override
  Future<String?> scan(ScanSource source) async {
    final photo = await _picker.pickImage(
      source: source == ScanSource.camera
          ? ImageSource.camera
          : ImageSource.gallery,
      maxWidth: 2560,
      maxHeight: 2560,
      imageQuality: 90,
      requestFullMetadata: false,
    );
    if (photo == null) return null;
    try {
      return await _recognize(photo.path);
    } finally {
      if (source == ScanSource.camera) {
        try {
          await File(photo.path).delete();
        } on FileSystemException {
          // The camera copy lives in the cache, which the system clears.
        }
      }
    }
  }

  Future<String> _recognize(String path) async {
    final input = InputImage.fromFilePath(path);
    // The Chinese model reads Latin script too, so one pass covers English,
    // European and Chinese labels. Latin is the fallback if it fails.
    try {
      return await _read(input, TextRecognitionScript.chinese);
    } on PlatformException {
      return _read(input, TextRecognitionScript.latin);
    }
  }

  Future<String> _read(InputImage input, TextRecognitionScript script) async {
    final recognizer = TextRecognizer(script: script);
    try {
      final result = await recognizer.processImage(input);
      return result.text;
    } finally {
      await recognizer.close();
    }
  }
}

/// Returns canned text, for tests.
class FakeLabelScanner implements LabelScanner {
  FakeLabelScanner(this.text);

  String? text;

  @override
  Future<String?> scan(ScanSource source) async => text;
}
