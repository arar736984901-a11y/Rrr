import 'dart:io';
import '../lib/services/license_service.dart';

void main(List<String> args) {
  String deviceId = '';
  String type = 'ANNUAL';
  int days = 365;
  String secret = 'CHANGE_THIS_SELLER_PRIVATE_SECRET_BEFORE_PRODUCTION';

  for (int i = 0; i < args.length; i++) {
    if (args[i] == '--device' && i + 1 < args.length) deviceId = args[++i];
    if (args[i] == '--type' && i + 1 < args.length) type = args[++i];
    if (args[i] == '--days' && i + 1 < args.length) days = int.tryParse(args[++i]) ?? 365;
    if (args[i] == '--secret' && i + 1 < args.length) secret = args[++i];
  }

  if (deviceId.isEmpty) {
    stderr.writeln('يرجى تمرير معرف الجهاز عبر --device');
    exit(1);
  }

  final now = DateTime.now().millisecondsSinceEpoch;
  final expiresAt = type == 'PERMANENT' ? null : now + Duration(days: days).inMilliseconds;

  final sig = LicenseService.signLicensePayload(
    deviceId: deviceId,
    licenseType: type,
    expiresAtMs: expiresAt,
    maxOps: null,
    sellerSecret: secret,
  );

  stdout.writeln('Device ID : $deviceId');
  stdout.writeln('Type      : $type');
  stdout.writeln('ExpiresAt : ${expiresAt ?? "PERMANENT"}');
  stdout.writeln('LicenseKey: $sig');
}
