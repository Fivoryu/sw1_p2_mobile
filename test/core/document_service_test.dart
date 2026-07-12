import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sw1_mobile/core/services/document_service.dart';

void main() {
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('sw1_doc_service_test_');
  });

  tearDown(() {
    tempDir.deleteSync(recursive: true);
  });

  group('DocumentService.validateFile', () {
    test('returns null for valid PDF', () {
      final file = File('${tempDir.path}/doc.pdf');
      file.writeAsBytesSync([1, 2, 3]); // small file < 10MB
      final error = DocumentService.validateFile(file);
      expect(error, isNull);
    });

    test('returns null for valid JPG', () {
      final file = File('${tempDir.path}/photo.jpg');
      file.writeAsBytesSync([1, 2, 3]);
      final error = DocumentService.validateFile(file);
      expect(error, isNull);
    });

    test('returns null for valid JPEG extension', () {
      final file = File('${tempDir.path}/photo.jpeg');
      file.writeAsBytesSync([1, 2, 3]);
      final error = DocumentService.validateFile(file);
      expect(error, isNull);
    });

    test('returns null for valid PNG', () {
      final file = File('${tempDir.path}/screenshot.png');
      file.writeAsBytesSync([1, 2, 3]);
      final error = DocumentService.validateFile(file);
      expect(error, isNull);
    });

    test('returns error for TXT extension', () {
      final file = File('${tempDir.path}/notes.txt');
      file.writeAsBytesSync([1, 2, 3]);
      final error = DocumentService.validateFile(file);
      expect(error, isNotNull);
      expect(error, contains('Formato no permitido'));
    });

    test('returns error for DOCX extension', () {
      final file = File('${tempDir.path}/report.docx');
      file.writeAsBytesSync([1, 2, 3]);
      final error = DocumentService.validateFile(file);
      expect(error, isNotNull);
      expect(error, contains('Formato no permitido'));
    });

    test('returns error for no extension', () {
      final file = File('${tempDir.path}/noextension');
      file.writeAsBytesSync([1, 2, 3]);
      final error = DocumentService.validateFile(file);
      expect(error, isNotNull);
      expect(error, contains('Formato no permitido'));
    });

    test('returns error for file > 10 MB', () {
      final file = File('${tempDir.path}/bigfile.pdf');
      // Create a sparse file that reports > 10 MB without using disk space.
      final raf = file.openSync(mode: FileMode.write);
      raf.setPositionSync(10 * 1024 * 1024 + 1); // 10 MB + 1 byte
      raf.writeByteSync(0);
      raf.closeSync();

      final error = DocumentService.validateFile(file);
      expect(error, isNotNull);
      expect(error, contains('10 MB'));
    });

    test('returns null for file exactly at 10 MB', () {
      final file = File('${tempDir.path}/exact10mb.pdf');
      final raf = file.openSync(mode: FileMode.write);
      // setPosition(N) + writeByte makes file size N+1, so we target 10MB - 1
      raf.setPositionSync(10 * 1024 * 1024 - 1);
      raf.writeByteSync(0);
      raf.closeSync();

      final error = DocumentService.validateFile(file);
      expect(error, isNull);
    });

    test('case-insensitive extension check', () {
      final file = File('${tempDir.path}/Doc.PDF');
      file.writeAsBytesSync([1, 2, 3]);
      final error = DocumentService.validateFile(file);
      expect(error, isNull);
    });
  });
}
