import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Helper untuk menyimpan foto barang ke direktori permanen milik aplikasi.
///
/// Path yang dikembalikan oleh `image_picker` berada di cache sementara
/// sehingga bisa hilang kapan saja. Helper ini menyalin file ke
/// `<app documents>/item_photos/` agar foto tetap tersedia.
class PhotoHelper {
  PhotoHelper._();

  static const String _photoDirName = 'item_photos';

  /// Menyalin [sourcePath] ke direktori permanen aplikasi dan mengembalikan
  /// path barunya. Mengembalikan `null` jika [sourcePath] null/kosong atau
  /// file sumber tidak ada.
  static Future<String?> savePhoto(String? sourcePath) async {
    if (sourcePath == null || sourcePath.isEmpty) return null;

    final sourceFile = File(sourcePath);
    if (!await sourceFile.exists()) return null;

    final documentsDir = await getApplicationDocumentsDirectory();
    final photoDir = Directory(p.join(documentsDir.path, _photoDirName));
    if (!await photoDir.exists()) {
      await photoDir.create(recursive: true);
    }

    // Jika file sudah berada di direktori foto aplikasi, tidak perlu disalin.
    if (p.isWithin(photoDir.path, sourcePath)) return sourcePath;

    final extension = p.extension(sourcePath).isEmpty
        ? '.jpg'
        : p.extension(sourcePath);
    final fileName =
        'item_${DateTime.now().millisecondsSinceEpoch}$extension';
    final destinationPath = p.join(photoDir.path, fileName);

    await sourceFile.copy(destinationPath);
    return destinationPath;
  }

  /// Menghapus foto lama yang dikelola aplikasi (berada di direktori
  /// `item_photos`). File di luar direktori tersebut tidak dihapus.
  static Future<void> deleteManagedPhoto(String? photoPath) async {
    if (photoPath == null || photoPath.isEmpty) return;

    try {
      final documentsDir = await getApplicationDocumentsDirectory();
      final photoDirPath = p.join(documentsDir.path, _photoDirName);
      if (!p.isWithin(photoDirPath, photoPath)) return;

      final file = File(photoPath);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // Penghapusan foto lama bersifat best-effort; abaikan kegagalan.
    }
  }
}
