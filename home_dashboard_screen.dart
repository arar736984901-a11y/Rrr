import 'package:flutter/material.dart';
import 'sales_meter_screen.dart';
import 'reports_and_tools_screen.dart';

class HomeDashboardScreen extends StatelessWidget {
  final String fiscalYear;
  final String username;
  final String role;

  const HomeDashboardScreen({
    super.key,
    required this.fiscalYear,
    required this.username,
    required this.role,
  });

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: Text('النظام المحاسبي — سنة $fiscalYear ($username)'),
        ),
        drawer: Drawer(
          child: ListView(
            children: [
              DrawerHeader(
                decoration: const BoxDecoration(color: Colors.teal),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    const Text('النظام المحاسبي المستقل',
                        style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                    Text('المستخدم: $username | الصلاحية: $role',
                        style: const TextStyle(color: Colors.white70)),
                  ],
                ),
              ),
              ListTile(
                leading: const Icon(Icons.point_of_sale),
                title: const Text('المبيعات وحاسبة العدادات'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => SalesMeterScreen(
                        fiscalYear: fiscalYear,
                        username: username,
                        role: role,
                      ),
                    ),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.assessment),
                title: const Text('التقارير، الأقفالات، النسخ الاحتياطي، التراخيص'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ReportsAndToolsScreen(
                        username: username,
                        role: role,
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: GridView.count(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            children: [
              _ShortcutCard(
                icon: Icons.receipt_long,
                title: 'فاتورة المبيعات والعدادات',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => SalesMeterScreen(
                      fiscalYear: fiscalYear,
                      username: username,
                      role: role,
                    ),
                  ),
                ),
              ),
              _ShortcutCard(
                icon: Icons.account_balance,
                title: 'التقارير والنسخ الاحتياطي والترخيص',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ReportsAndToolsScreen(
                      username: username,
                      role: role,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ShortcutCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final VoidCallback onTap;

  const _ShortcutCard({required this.icon, required this.title, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Card(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 42, color: Colors.teal),
            const SizedBox(height: 10),
            Text(title, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }
}
