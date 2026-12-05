import 'dart:io';
import 'dart:typed_data';

/// Where a receipt saved as a file goes. An interface so tests keep the bytes in memory instead of writing to the disk of the machine.
abstract interface class ReceiptFileSaver {
  /// Saves [bytes] as [fileName] and returns the full path it was written to. Throws when it cannot be written.
  Future<String> savePdf(String fileName, Uint8List bytes);
}

/// Saves into the Documents folder of the signed-in Windows user: `Documents\AICOS\Hoa-don`. A name already taken gets a number, so a
/// receipt saved earlier is never overwritten.
class DocumentsReceiptSaver implements ReceiptFileSaver {
  /// [folder] is for tests: a folder to save into instead of the Documents one.
  const DocumentsReceiptSaver({this.folder});
  final String? folder;

  @override
  Future<String> savePdf(String fileName, Uint8List bytes) async {
    final home = Platform.environment['USERPROFILE'];
    if (folder == null && (home == null || home.isEmpty)) {
      throw const FileSystemException('Không tìm thấy thư mục Tài liệu.');
    }
    final dir = Directory(
      folder ??
          '$home${Platform.pathSeparator}Documents${Platform.pathSeparator}AICOS${Platform.pathSeparator}Hoa-don',
    );
    await dir.create(recursive: true);
    final base = fileName.replaceAll(RegExp(r'[^A-Za-z0-9_.-]'), '-');
    var file = File('${dir.path}${Platform.pathSeparator}$base.pdf');
    for (var n = 2; await file.exists(); n++) {
      file = File('${dir.path}${Platform.pathSeparator}$base-$n.pdf');
    }
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }
}
