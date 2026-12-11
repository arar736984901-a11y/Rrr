import 'package:flutter/material.dart';
import '../database/database_helper.dart';
import 'home_dashboard_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _userCtrl = TextEditingController(text: 'admin');
  final _passCtrl = TextEditingController(text: 'admin123');
  String _selectedYear = '2026';
  String _error = '';

  Future<void> _login() async {
    final db = await DatabaseHelper.instance.database;
    final hash = DatabaseHelper.hashPassword(_passCtrl.text.trim());
    final rows = await db.query(
      'users',
      where: 'username = ? AND password_hash = ? AND is_active = 1',
      whereArgs: [_userCtrl.text.trim(), hash],
    );

    if (rows.isEmpty) {
      setState(() => _error = 'اسم المستخدم أو كلمة المرور غير صحيحة');
      return;
    }

    final user = rows.first;
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => HomeDashboardScreen(
          fiscalYear: _selectedYear,
          username: user['username'] as String,
          role: user['role'] as String,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('الدخول إلى النظام المحاسبي')),
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _selectedYear,
                decoration: const InputDecoration(
                  labelText: 'السنة المالية',
                  filled: true,
                  fillColor: Color(0xFFFFF8E1),
                ),
                items: const [
                  DropdownMenuItem(value: '2026', child: Text('2026')),
                ],
                onChanged: (v) => setState(() => _selectedYear = v ?? '2026'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _userCtrl,
                decoration: const InputDecoration(
                  labelText: 'رمز / اسم المستخدم',
                  filled: true,
                  fillColor: Color(0xFFFFF8E1),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _passCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'كلمة السر',
                  filled: true,
                  fillColor: Color(0xFFFFF8E1),
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: _login,
                child: const Text('دخول (موافق)'),
              ),
              if (_error.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(_error, style: TextStyle(color: Colors.red.shade800, fontWeight: FontWeight.bold)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
