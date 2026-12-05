import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:aicos_mobile/desktop/receipts/desktop_receipt_printer.dart'
    show PrintOutcome;
import 'package:aicos_mobile/desktop/receipts/receipt_files.dart';
import 'package:aicos_mobile/desktop/receipts/receipt_pdf.dart';
import 'package:flutter/widgets.dart' show Key;
import 'package:flutter_test/flutter_test.dart';

import 'cashier_api_fake.dart';
import 'desktop_receipt_test.dart'
    show RecordingPrinter, openReceipt, openTable;

String latin(Uint8List bytes) => latin1.decode(bytes);

void main() {
  group('the receipt as a PDF', () {
    final rgb = Uint8List.fromList([
      for (var i = 0; i < 4 * 6; i++) ...[i * 10 % 256, 255 - i, i],
    ]);

    test(
      'is one page, 80 mm wide, as tall as the picture, with a valid table of offsets',
      () {
        final pdf = receiptPdf(rgb: rgb, width: 4, height: 6);
        final text = latin(pdf);
        expect(text, startsWith('%PDF-1.4'));
        expect(text.trimRight(), endsWith('%%EOF'));
        // 80 mm = 226.77 pt, and the page keeps the ratio of the picture 4 × 6.
        expect(text, contains('/MediaBox [0 0 226.77 340.16]'));
        expect(text, contains('/Count 1'));
        // Every offset in the table points at its object.
        final start = int.parse(
          RegExp(r'startxref\n(\d+)').firstMatch(text)!.group(1)!,
        );
        expect(text.substring(start), startsWith('xref'));
        final entries = RegExp(r'(\d{10}) 00000 n ').allMatches(text).toList();
        expect(entries, hasLength(5));
        for (final (i, m) in entries.indexed) {
          expect(
            text.substring(int.parse(m.group(1)!)),
            startsWith('${i + 1} 0 obj'),
          );
        }
      },
    );

    test(
      'keeps every pixel: the stored picture inflates to what was given',
      () {
        final pdf = receiptPdf(rgb: rgb, width: 4, height: 6);
        final text = latin(pdf);
        final length = int.parse(
          RegExp(r'/Length (\d+) >>\nstream').allMatches(text).last.group(1)!,
        );
        final from =
            text.indexOf('stream\n', text.indexOf('/Subtype /Image')) + 7;
        final inflated = zlib.decode(pdf.sublist(from, from + length));
        expect(inflated, rgb);
        expect(text, contains('/Width 4 /Height 6'));
      },
    );

    test('refuses a picture that does not match its size', () {
      expect(
        () => receiptPdf(rgb: rgb, width: 4, height: 5),
        throwsArgumentError,
      );
      expect(
        () => receiptPdf(rgb: Uint8List(0), width: 0, height: 0),
        throwsArgumentError,
      );
    });

    test('see-through pixels become white paper, solid ones stay', () {
      final rgb = rgbaOnWhite(
        Uint8List.fromList([0, 0, 0, 255, 10, 20, 30, 0, 0, 0, 0, 128]),
      );
      expect(rgb, [0, 0, 0, 255, 255, 255, 127, 127, 127]);
    });
  });

  group('saving into a folder', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('aicos-pdf-test'));
    tearDown(() => dir.deleteSync(recursive: true));

    test(
      'writes the bytes, never over an earlier file, with a safe name',
      () async {
        final saver = DocumentsReceiptSaver(folder: '${dir.path}/sub');
        final first = await saver.savePdf(
          'hoa-don_1',
          Uint8List.fromList([1, 2, 3]),
        );
        final second = await saver.savePdf(
          'hoa-don_1',
          Uint8List.fromList([4]),
        );
        final odd = await saver.savePdf('a/b:c', Uint8List.fromList([5]));
        expect(File(first).readAsBytesSync(), [1, 2, 3]);
        expect(File(second).readAsBytesSync(), [4]);
        expect(first, isNot(second));
        expect(second, endsWith('hoa-don_1-2.pdf'));
        expect(odd, endsWith('a-b-c.pdf'));
      },
    );
  });

  group('the preview dialog', () {
    Future<void> savePdf(
      WidgetTester tester, {
      String button = 'receipt-pdf',
    }) async {
      await tester.tap(find.byKey(Key(button)));
      // Drawing the picture is real asynchronous work: let it run between frames.
      for (var i = 0; i < 30; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 40)),
        );
        await tester.pump(const Duration(milliseconds: 20));
      }
    }

    testWidgets(
      '"Lưu PDF" saves the receipt as a PDF, says where, and changes nothing',
      (tester) async {
        final files = MemoryReceiptSaver();
        final (api, _) = await pumpCashier(tester, receiptFiles: files);
        await openTable(tester, 'S01');
        await openReceipt(tester);
        await savePdf(tester);
        expect(files.saved, hasLength(1));
        final name = files.saved.keys.single;
        expect(name, matches(RegExp(r'^tam-tinh_\d{8}-\d{6}$')));
        final pdf = files.saved.values.single;
        expect(latin(pdf), startsWith('%PDF-1.4'));
        // A real picture was drawn: more than a few bytes, 3x the 336 px of the preview.
        expect(pdf.length, greaterThan(2000));
        expect(
          find.textContaining('Đã lưu PDF: C:/Memory/$name.pdf'),
          findsOneWidget,
        );
        expect(api.writes, isEmpty);
      },
    );

    testWidgets('a folder that cannot be written says so', (tester) async {
      final files = MemoryReceiptSaver()..fail = true;
      await pumpCashier(tester, receiptFiles: files);
      await openTable(tester, 'S01');
      await openReceipt(tester);
      await savePdf(tester);
      expect(files.saved, isEmpty);
      expect(find.textContaining('Chưa lưu được PDF'), findsOneWidget);
      expect(find.textContaining('Đã lưu PDF'), findsNothing);
    });

    testWidgets(
      '"In" with no printer adapter gives the receipt as a PDF file, and prints nothing',
      (tester) async {
        final files = MemoryReceiptSaver();
        final (api, _) = await pumpCashier(tester, receiptFiles: files);
        await openTable(tester, 'S01');
        await openReceipt(tester);
        await savePdf(tester, button: 'receipt-print');
        expect(files.saved, hasLength(1));
        expect(latin(files.saved.values.single), startsWith('%PDF-1.4'));
        expect(find.textContaining('Đã lưu PDF'), findsOneWidget);
        expect(find.textContaining('chưa in gì'), findsNothing);
        expect(api.writes, isEmpty);
      },
    );

    testWidgets('"In" with a printer sends it there and saves no PDF', (
      tester,
    ) async {
      final files = MemoryReceiptSaver();
      final printer = RecordingPrinter(PrintOutcome.handedOff);
      await pumpCashier(tester, receiptFiles: files, receiptPrinter: printer);
      await openTable(tester, 'S01');
      await openReceipt(tester);
      await savePdf(tester, button: 'receipt-print');
      expect(printer.jobs, hasLength(1));
      expect(files.saved, isEmpty);
      expect(find.textContaining('Chưa xác nhận giấy đã in'), findsOneWidget);
    });
  });
}
