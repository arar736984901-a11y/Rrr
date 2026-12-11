import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'schema_sql.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._internal();
  DatabaseHelper._internal();

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _initDb();
    return _db!;
  }

  static String hashPassword(String raw) {
    return sha256.convert(utf8.encode(raw)).toString();
  }

  Future<Database> _initDb() async {
    final dir = await getApplicationDocumentsDirectory();
    final dbPath = p.join(dir.path, 'accounting_erp.db');

    return openDatabase(
      dbPath,
      version: 1,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON;');
      },
      onCreate: (db, version) async {
        final statements = SchemaSql.createTablesSql.split(';');
        for (final stmt in statements) {
          final trimmed = stmt.trim();
          if (trimmed.isNotEmpty) {
            await db.execute('$trimmed;');
          }
        }
        await _seedInitialData(db);
      },
    );
  }

  Future<void> _seedInitialData(Database db) async {
    final now = DateTime.now().millisecondsSinceEpoch;

    final companyId = await db.insert('companies', {
      'name_ar': 'المنشأة التجارية المتكاملة',
      'name_en': 'Integrated Commercial Enterprise',
      'tax_no': '300000000000003',
      'phone': '',
      'address': '',
      'base_currency': 'SAR',
      'created_at': now,
    });

    final branchId = await db.insert('branches', {
      'company_id': companyId,
      'code': 'BR-01',
      'name_ar': 'الفرع الرئيسي',
      'is_active': 1,
    });

    await db.insert('fiscal_years', {
      'year_code': '2026',
      'start_date': DateTime(2026, 1, 1).millisecondsSinceEpoch,
      'end_date': DateTime(2026, 12, 31, 23, 59, 59).millisecondsSinceEpoch,
      'is_closed': 0,
    });

    await db.insert('currencies', {
      'code': 'SAR',
      'name_ar': 'ريال سعودي',
      'symbol': 'ر.س',
      'rate_to_base_micros': 1000000,
      'is_base': 1,
    });
    await db.insert('currencies', {
      'code': 'USD',
      'name_ar': 'دولار أمريكي',
      'symbol': r'$',
      'rate_to_base_micros': 3750000,
      'is_base': 0,
    });
    await db.insert('currencies', {
      'code': 'YER',
      'name_ar': 'ريال يمني',
      'symbol': 'ر.ي',
      'rate_to_base_micros': 4000,
      'is_base': 0,
    });

    final accounts = [
      ['1', 'الأصول', null, 1, 'ASSET', 'DEBIT', 0],
      ['11', 'الأصول المتداولة', '1', 2, 'ASSET', 'DEBIT', 0],
      ['1101', 'النقدية والصناديق', '11', 3, 'ASSET', 'DEBIT', 0],
      ['110101', 'الصندوق الرئيسي', '1101', 4, 'ASSET', 'DEBIT', 1],
      ['1102', 'البنوك والحوالات', '11', 3, 'ASSET', 'DEBIT', 0],
      ['110201', 'البنك الرئيسي', '1102', 4, 'ASSET', 'DEBIT', 1],
      ['1103', 'العملاء والمدينون', '11', 3, 'ASSET', 'DEBIT', 0],
      ['110301', 'عملاء المبيعات الآجلة', '1103', 4, 'ASSET', 'DEBIT', 1],
      ['1104', 'المخزون السلعي', '11', 3, 'ASSET', 'DEBIT', 0],
      ['110401', 'مخزون البضاعة والعدادات', '1104', 4, 'ASSET', 'DEBIT', 1],

      ['2', 'الخصوم', null, 1, 'LIABILITY', 'CREDIT', 0],
      ['21', 'الخصوم المتداولة', '2', 2, 'LIABILITY', 'CREDIT', 0],
      ['2101', 'الموردون والدائنون', '21', 3, 'LIABILITY', 'CREDIT', 0],
      ['210101', 'موردو المشتريات', '2101', 4, 'LIABILITY', 'CREDIT', 1],

      ['3', 'حقوق الملكية', null, 1, 'EQUITY', 'CREDIT', 0],
      ['31', 'رأس المال والأرباح', '3', 2, 'EQUITY', 'CREDIT', 0],
      ['3101', 'رأس المال', '31', 3, 'EQUITY', 'CREDIT', 0],
      ['310101', 'رأس المال المدفوع', '3101', 4, 'EQUITY', 'CREDIT', 1],

      ['4', 'الإيرادات', null, 1, 'REVENUE', 'CREDIT', 0],
      ['41', 'إيرادات النشاط', '4', 2, 'REVENUE', 'CREDIT', 0],
      ['4101', 'إيرادات المبيعات', '41', 3, 'REVENUE', 'CREDIT', 0],
      ['410101', 'مبيعات نقدية وآجلة وعدادات', '4101', 4, 'REVENUE', 'CREDIT', 1],

      ['5', 'المصروفات', null, 1, 'EXPENSE', 'DEBIT', 0],
      ['51', 'تكلفة المبيعات والمصروفات التشغيلية', '5', 2, 'EXPENSE', 'DEBIT', 0],
      ['5101', 'تكلفة البضاعة المباعة والمصروفات', '51', 3, 'EXPENSE', 'DEBIT', 0],
      ['510101', 'مصروفات تشغيلية عامة', '5101', 4, 'EXPENSE', 'DEBIT', 1],
    ];

    for (final acc in accounts) {
      await db.insert('chart_of_accounts', {
        'code': acc[0],
        'name_ar': acc[1],
        'parent_code': acc[2],
        'level': acc[3],
        'account_type': acc[4],
        'normal_side': acc[5],
        'is_postable': acc[6],
        'balance_minor': 0,
      });
    }

    await db.insert('cashboxes', {
      'branch_id': branchId,
      'code': 'CSH-01',
      'name_ar': 'الصندوق الرئيسي',
      'account_code': '110101',
      'currency_code': 'SAR',
      'balance_minor': 0,
    });

    await db.insert('parties', {
      'party_type': 'CUSTOMER',
      'code': 'CUS-001',
      'name_ar': 'عميل نقدي / عام',
      'phone': '',
      'account_code': '110301',
      'balance_minor': 0,
    });

    await db.insert('parties', {
      'party_type': 'SUPPLIER',
      'code': 'SUP-001',
      'name_ar': 'مورد عام',
      'phone': '',
      'account_code': '210101',
      'balance_minor': 0,
    });

    await db.insert('items', {
      'code': 'ITM-MTR7',
      'name_ar': 'خدمة/وحدة عداد 7 خانات (×10)',
      'unit_name': 'وحدة',
      'sale_price_minor': 100,
      'cost_price_minor': 50,
      'revenue_account_code': '410101',
      'expense_account_code': '510101',
      'inventory_account_code': '110401',
      'is_meter_item': 1,
      'default_meter_digits': 7,
      'default_meter_multiplier': 10,
    });

    await db.insert('items', {
      'code': 'ITM-MTR8',
      'name_ar': 'خدمة/وحدة عداد 8 خانات (×1)',
      'unit_name': 'وحدة',
      'sale_price_minor': 100,
      'cost_price_minor': 50,
      'revenue_account_code': '410101',
      'expense_account_code': '510101',
      'inventory_account_code': '110401',
      'is_meter_item': 1,
      'default_meter_digits': 8,
      'default_meter_multiplier': 1,
    });

    await db.insert('users', {
      'username': 'admin',
      'password_hash': hashPassword('admin123'),
      'full_name': 'مدير النظام',
      'role': 'ADMIN',
      'is_active': 1,
    });

    const screens = [
      'documents',
      'vouchers',
      'journal',
      'chart_of_accounts',
      'closures',
      'permissions',
      'reports',
      'backup',
      'license',
      'company',
    ];

    for (final s in screens) {
      await db.insert('permissions', {
        'role': 'ADMIN',
        'screen_key': s,
        'can_add': 1,
        'can_edit': 1,
        'can_delete': 1,
        'can_post': 1,
        'can_unpost': 1,
        'can_print': 1,
        'can_unlock': 1,
      });

      await db.insert('permissions', {
        'role': 'USER',
        'screen_key': s,
        'can_add': 1,
        'can_edit': 0,
        'can_delete': 0,
        'can_post': 0,
        'can_unpost': 0,
        'can_print': 1,
        'can_unlock': 0,
      });
    }

    await db.insert('license_state', {
      'id': 1,
      'device_id': 'DEV-LOCAL-001',
      'license_type': 'TRIAL',
      'issued_at': now,
      'expires_at': now + const Duration(days: 15).inMilliseconds,
      'max_ops': 50,
      'used_ops': 0,
      'signature': null,
      'last_seen_ts': now,
      'is_blocked': 0,
    });
  }
}
