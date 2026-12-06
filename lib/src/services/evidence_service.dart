import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:path_provider/path_provider.dart';

class EvidenceService {
  static Future<Directory> _getVaultDir() async {
    final dir = await getApplicationDocumentsDirectory();
    final vault = Directory('${dir.path}/evidence_vault');
    if (!await vault.exists()) {
      await vault.create(recursive: true);
    }
    return vault;
  }

  static Future<File> _getIndexFile() async {
    final vault = await _getVaultDir();
    return File('${vault.path}/index.json');
  }

  static Future<Map<String, dynamic>> registerFile(
    File source, {
    String? customName,
    String kind = 'media',
    Map<String, dynamic>? extraMetadata,
  }) async {
    final bytes = await source.readAsBytes();
    final digest = sha256.convert(bytes).toString();
    final vault = await _getVaultDir();

    String displayName = (customName != null && customName.trim().isNotEmpty)
        ? customName.trim()
        : source.uri.pathSegments.last;

    final ext = source.uri.pathSegments.last.contains('.')
        ? '.${source.uri.pathSegments.last.split('.').last}'
        : '';
    if (ext.isNotEmpty && !displayName.toLowerCase().endsWith(ext.toLowerCase())) {
      displayName = '$displayName$ext';
    }

    final safeFileName = displayName.replaceAll(
      RegExp(r'[^a-zA-Z0-9._-]'),
      '_',
    );
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final destination = File('${vault.path}/${timestamp}_$safeFileName');
    await source.copy(destination.path);

    final record = <String, dynamic>{
      'id': timestamp.toString(),
      'kind': kind,
      'original_name': displayName,
      'stored_path': destination.path,
      'sha256': digest,
      'size_bytes': bytes.length,
      'created_at_utc': DateTime.now().toUtc().toIso8601String(),
      if (extraMetadata != null) 'metadata': extraMetadata,
    };

    final index = await _getIndexFile();
    List<dynamic> rows = [];
    if (await index.exists()) {
      try {
        rows = jsonDecode(await index.readAsString()) as List<dynamic>;
      } catch (_) {}
    }
    rows.add(record);
    await index.writeAsString(const JsonEncoder.withIndent('  ').convert(rows));
    return record;
  }

  static Future<Map<String, dynamic>> registerRecord(
    String title,
    Map<String, dynamic> data, {
    String kind = 'behavioral_snapshot',
  }) async {
    final vault = await _getVaultDir();
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final safeTitle = title.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final jsonFile = File('${vault.path}/${timestamp}_$safeTitle.json');

    final jsonContent = const JsonEncoder.withIndent('  ').convert(data);
    await jsonFile.writeAsString(jsonContent);

    final bytes = utf8.encode(jsonContent);
    final digest = sha256.convert(bytes).toString();

    final record = <String, dynamic>{
      'id': timestamp.toString(),
      'kind': kind,
      'original_name': '$safeTitle.json',
      'stored_path': jsonFile.path,
      'sha256': digest,
      'size_bytes': bytes.length,
      'created_at_utc': DateTime.now().toUtc().toIso8601String(),
      'data': data,
    };

    final index = await _getIndexFile();
    List<dynamic> rows = [];
    if (await index.exists()) {
      try {
        rows = jsonDecode(await index.readAsString()) as List<dynamic>;
      } catch (_) {}
    }
    rows.add(record);
    await index.writeAsString(const JsonEncoder.withIndent('  ').convert(rows));
    return record;
  }

  static Future<String> verifyIntegrity(String storedPath, String registeredSha256) async {
    final file = File(storedPath);
    if (!await file.exists()) return 'missing';
    try {
      final bytes = await file.readAsBytes();
      final currentHash = sha256.convert(bytes).toString();
      if (currentHash.toLowerCase() == registeredSha256.toLowerCase()) {
        return 'verified';
      }
      return 'tampered';
    } catch (_) {
      return 'error';
    }
  }

  static Future<bool> delete(String idOrHash) async {
    final index = await _getIndexFile();
    if (!await index.exists()) return false;
    try {
      final rows = (jsonDecode(await index.readAsString()) as List<dynamic>).toList();
      final target = rows.firstWhere(
        (r) => r['id'] == idOrHash || r['sha256'] == idOrHash,
        orElse: () => null,
      );
      if (target != null) {
        rows.remove(target);
        final path = target['stored_path']?.toString();
        if (path != null) {
          final file = File(path);
          if (await file.exists()) await file.delete();
        }
        await index.writeAsString(const JsonEncoder.withIndent('  ').convert(rows));
        return true;
      }
    } catch (_) {}
    return false;
  }

  static Future<List<dynamic>> list() async {
    final index = await _getIndexFile();
    if (!await index.exists()) return [];
    try {
      return jsonDecode(await index.readAsString()) as List<dynamic>;
    } catch (_) {
      return [];
    }
  }
}
