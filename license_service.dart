import 'dart:convert';
import 'package:crypto/crypto.dart';
import '../database/database_helper.dart';

class LicenseService {
  static const String _defaultSellerSecret = 'CHANGE_THIS_SELLER_PRIVATE_SECRET_BEFORE_PRODUCTION';

  static String signLicensePayload({
    required String deviceId,
    required String licenseType,
    int? expiresAtMs,
    int? maxOps,
    String sellerSecret = _defaultSellerSecret,
  }) {
    final payload = '$deviceId|$licenseType|${expiresAtMs ?? 0}|${maxOps ?? 0}';
    final hmac = Hmac(sha256, utf8.encode(sellerSecret));
    return hmac.convert(utf8.encode(payload)).toString();
  }

  Future<Map<String, dynamic>> getLicenseState() async {
    final db = await DatabaseHelper.instance.database;
    final rows = await db.query('license_state', where: 'id = 1');
    return rows.isNotEmpty ? rows.first : {};
  }

  Future<void> activateLicense({
    required String licenseType,
    int days = 365,
    required String signature,
    String sellerSecret = _defaultSellerSecret,
  }) async {
    final db = await DatabaseHelper.instance.database;
    final rows = await db.query('license_state', where: 'id = 1');
    if (rows.isEmpty) throw Exception('سجل الترخيص غير موجود');

    final deviceId = rows.first['device_id'] as String;
    final now = DateTime.now().millisecondsSinceEpoch;
    final expiresAt =
        licenseType == 'PERMANENT' ? null : now + Duration(days: days).inMilliseconds;

    final expectedSig = signLicensePayload(
      deviceId: deviceId,
      licenseType: licenseType,
      expiresAtMs: expiresAt,
      maxOps: null,
      sellerSecret: sellerSecret,
    );

    if (signature.trim() != expectedSig) {
      throw Exception('مفتاح التفعيل غير مطابق لمعرف الجهاز أو نوع الترخيص');
    }

    await db.update(
      'license_state',
      {
        'license_type': licenseType,
        'issued_at': now,
        'expires_at': expiresAt,
        'max_ops': null,
        'signature': signature.trim(),
        'last_seen_ts': now,
        'is_blocked': 0,
      },
      where: 'id = 1',
    );
  }
}
