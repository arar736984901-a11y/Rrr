import 'package:flutter/material.dart';
import '../core/money.dart';
import '../database/database_helper.dart';
import '../services/backup_service.dart';
import '../services/license_service.dart';

class ReportsAndToolsScreen extends StatefulWidget {
  final String username;
  final String role;

  const ReportsAndToolsScreen({
    super.key,
    required this.username,
    required this.role,
  });

  @override
  State<ReportsAndToolsScreen> createState() => _ReportsAndToolsScreenState();
}

class _ReportsAndToolsScreenState extends State<ReportsAndToolsScreen> {
  final _keyCtrl = TextEditingController();
  String _selectedType = 'ANNUAL';
  final int _days = 365;
  List<Map<String, Object?>> _accounts = [];
  Map<String, dynamic> _license = {};
  String _msg = '';

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final db = await DatabaseHelper.instance.database;
    final accs = await db.query('chart_of_accounts', orderBy: 'code ASC');
    final lic = await LicenseService().getLicenseState();
    setState(() {
      _accounts = accs;
      _license = lic;
    });
  }

  Future<void> _backupNow() async {
    try {
      final f = await BackupService().createBackupFile();
      setState(() => _msg = 'تم إنشاء نسخة احتياطية: ${f.path}');
    } catch (e) {
      setState(() => _msg = e.toString());
    }
  }

  Future<void> _activate() async {
    try {
      await LicenseService().activateLicense(
        licenseType: _selectedType,
        days: _days,
        signature: _keyCtrl.text,
      );
      await _loadData();
      setState(() => _msg = 'تم تفعيل الترخيص بنجاح');
    } catch (e) {
      setState(() => _msg = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('ميزان المراجعة، النسخ الاحتياطي، والتراخيص')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('حالة الترخيص', style: TextStyle(fontWeight: FontWeight.bold)),
                    Text('معرف الجهاز: ${_license['device_id'] ?? '-'}'),
                    Text('النوع: ${_license['license_type'] ?? '-'} | العمليات المستخدمة: ${_license['used_ops'] ?? 0}'),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      initialValue: _selectedType,
                      decoration: const InputDecoration(labelText: 'نوع الترخيص'),
                      items: const [
                        DropdownMenuItem(value: 'ANNUAL', child: Text('سنوي')),
                        DropdownMenuItem(value: 'PERMANENT', child: Text('دائم')),
                      ],
                      onChanged: (v) => setState(() {
                        _selectedType = v ?? 'ANNUAL';
                      }),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _keyCtrl,
                      decoration: const InputDecoration(labelText: 'مفتاح التفعيل'),
                    ),
                    const SizedBox(height: 8),
                    ElevatedButton(onPressed: _activate, child: const Text('تفعيل النسخة')),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: _backupNow,
              icon: const Icon(Icons.backup),
              label: const Text('نسخ احتياطي فوري الآن'),
            ),
            if (_msg.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(_msg, style: const TextStyle(fontWeight: FontWeight.bold)),
            ],
            const SizedBox(height: 16),
            const Text('أرصدة شجرة الحسابات (ميزان المراجعة)',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const Divider(),
            ..._accounts.map(
              (a) => ListTile(
                dense: true,
                title: Text('${a['code']} — ${a['name_ar']}'),
                trailing: Text(Money.format((a['balance_minor'] as int?) ?? 0)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
