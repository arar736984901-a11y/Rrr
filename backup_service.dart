import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import '../database/database_helper.dart';

class BackupService {
  final DatabaseHelper _dbHelper;
  BackupService({DatabaseHelper? dbHelper}) : _dbHelper = dbHelper ?? DatabaseHelper.instance;

  Future<Directory> getBackupDirectory() async {
    final extDir = await getExternalStorageDirectory();
    final baseDir = extDir ?? await getApplicationDocumentsDirectory();
    final backupDir = Directory(p.join(baseDir.path, 'AccountingERP_Backups'));
    if (!await backupDir.exists()) {
      await backupDir.create(recursive: true);
    }
    return backupDir;
  }

  Future<File> createBackupFile() async {
    final db = await _dbHelper.database;
    final backupDir = await getBackupDirectory();
    final stamp = DateTime.now().toIso8601String().replaceAll(':', '-').split('.').first;
    final outPath = p.join(backupDir.path, 'backup_$stamp.db');

    await db.execute("VACUUM INTO '$outPath';");

    final file = File(outPath);
    final bytes = await file.readAsBytes();
    final digest = sha256.convert(bytes).toString();
    final shaFile = File('$outPath.sha256');
    await shaFile.writeAsString(digest);

    return file;
  }

  Future<void> runDailyIfDue() async {
    final backupDir = await getBackupDirectory();
    final files = backupDir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.db'))
        .toList()
      ..sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));

    if (files.isEmpty) {
      await createBackupFile();
      return;
    }

    final diff = DateTime.now().difference(files.first.lastModifiedSync());
    if (diff.inHours >= 24) {
      await createBackupFile();
    }
  }

  Future<bool> restoreBackupFile(File backupFile) async {
    if (!await backupFile.exists()) return false;

    final shaFile = File('${backupFile.path}.sha256');
    if (await shaFile.exists()) {
      final expectedHash = (await shaFile.readAsString()).trim();
      final actualHash = sha256.convert(await backupFile.readAsBytes()).toString();
      if (expectedHash != actualHash) {
        throw Exception('فشل التحقق من بصمة SHA-256 لملف النسخة الاحتياطية');
      }
    }

    final testDb = await openDatabase(backupFile.path, readOnly: true);
    try {
      final res = await testDb.rawQuery('PRAGMA integrity_check;');
      final status = res.isNotEmpty ? res.first.values.first.toString() : '';
      if (status.toLowerCase() != 'ok') {
        throw Exception('ملف النسخة الاحتياطية تالف: $status');
      }
    } finally {
      await testDb.close();
    }

    final appDir = await getApplicationDocumentsDirectory();
    final targetPath = p.join(appDir.path, 'accounting_erp.db');
    await backupFile.copy(targetPath);
    return true;
  }
}
