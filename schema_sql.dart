/// مخطط قاعدة بيانات SQLite المتكامل للنظام المحاسبي المستقل
class SchemaSql {
  static const String createTablesSql = '''
PRAGMA foreign_keys = ON;

CREATE TABLE IF NOT EXISTS companies (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name_ar TEXT NOT NULL,
  name_en TEXT,
  tax_no TEXT,
  phone TEXT,
  address TEXT,
  logo_base64 TEXT,
  base_currency TEXT NOT NULL DEFAULT 'SAR',
  created_at INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS branches (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  company_id INTEGER NOT NULL,
  code TEXT NOT NULL UNIQUE,
  name_ar TEXT NOT NULL,
  is_active INTEGER NOT NULL DEFAULT 1,
  FOREIGN KEY (company_id) REFERENCES companies(id)
);

CREATE TABLE IF NOT EXISTS fiscal_years (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  year_code TEXT NOT NULL UNIQUE,
  start_date INTEGER NOT NULL,
  end_date INTEGER NOT NULL,
  is_closed INTEGER NOT NULL DEFAULT 0
);

CREATE TABLE IF NOT EXISTS currencies (
  code TEXT PRIMARY KEY,
  name_ar TEXT NOT NULL,
  symbol TEXT NOT NULL,
  rate_to_base_micros INTEGER NOT NULL,
  is_base INTEGER NOT NULL DEFAULT 0
);

CREATE TABLE IF NOT EXISTS chart_of_accounts (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  code TEXT NOT NULL UNIQUE,
  name_ar TEXT NOT NULL,
  parent_code TEXT,
  level INTEGER NOT NULL,
  account_type TEXT NOT NULL,
  normal_side TEXT NOT NULL,
  is_postable INTEGER NOT NULL DEFAULT 1,
  balance_minor INTEGER NOT NULL DEFAULT 0
);

CREATE TABLE IF NOT EXISTS cashboxes (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  branch_id INTEGER NOT NULL,
  code TEXT NOT NULL UNIQUE,
  name_ar TEXT NOT NULL,
  account_code TEXT NOT NULL,
  currency_code TEXT NOT NULL,
  balance_minor INTEGER NOT NULL DEFAULT 0,
  FOREIGN KEY (branch_id) REFERENCES branches(id)
);

CREATE TABLE IF NOT EXISTS parties (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  party_type TEXT NOT NULL,
  code TEXT NOT NULL UNIQUE,
  name_ar TEXT NOT NULL,
  phone TEXT,
  account_code TEXT NOT NULL,
  balance_minor INTEGER NOT NULL DEFAULT 0
);

CREATE TABLE IF NOT EXISTS items (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  code TEXT NOT NULL UNIQUE,
  name_ar TEXT NOT NULL,
  unit_name TEXT NOT NULL,
  sale_price_minor INTEGER NOT NULL DEFAULT 0,
  cost_price_minor INTEGER NOT NULL DEFAULT 0,
  revenue_account_code TEXT NOT NULL DEFAULT '410101',
  expense_account_code TEXT NOT NULL DEFAULT '510101',
  inventory_account_code TEXT NOT NULL DEFAULT '110401',
  is_meter_item INTEGER NOT NULL DEFAULT 0,
  default_meter_digits INTEGER NOT NULL DEFAULT 8,
  default_meter_multiplier INTEGER NOT NULL DEFAULT 1
);

CREATE TABLE IF NOT EXISTS stock_balances (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  branch_id INTEGER NOT NULL,
  item_id INTEGER NOT NULL,
  qty_milli INTEGER NOT NULL DEFAULT 0,
  UNIQUE(branch_id, item_id)
);

CREATE TABLE IF NOT EXISTS sequences (
  doc_type TEXT NOT NULL,
  year_code TEXT NOT NULL,
  prefix TEXT NOT NULL,
  last_no INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (doc_type, year_code)
);

CREATE TABLE IF NOT EXISTS documents_header (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  doc_type TEXT NOT NULL,
  doc_no TEXT NOT NULL UNIQUE,
  reference_no TEXT,
  doc_date INTEGER NOT NULL,
  fiscal_year TEXT NOT NULL,
  branch_id INTEGER NOT NULL,
  currency_code TEXT NOT NULL,
  exchange_rate_micros INTEGER NOT NULL,
  cashbox_id INTEGER,
  party_id INTEGER,
  party_account_code TEXT,
  total_minor INTEGER NOT NULL DEFAULT 0,
  is_posted INTEGER NOT NULL DEFAULT 0,
  print_count INTEGER NOT NULL DEFAULT 0,
  receiver_sig TEXT,
  cashier_sig TEXT,
  accountant_sig TEXT,
  created_by TEXT NOT NULL,
  created_at INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS document_lines (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  document_id INTEGER NOT NULL,
  line_no INTEGER NOT NULL,
  item_id INTEGER,
  description TEXT NOT NULL,
  meter_start INTEGER,
  meter_end INTEGER,
  meter_digits INTEGER NOT NULL DEFAULT 8,
  meter_multiplier INTEGER NOT NULL DEFAULT 1,
  qty_milli INTEGER NOT NULL DEFAULT 1000,
  unit_price_minor INTEGER NOT NULL DEFAULT 0,
  line_total_minor INTEGER NOT NULL DEFAULT 0,
  FOREIGN KEY (document_id) REFERENCES documents_header(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS journal_entries (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  entry_no TEXT NOT NULL UNIQUE,
  entry_date INTEGER NOT NULL,
  fiscal_year TEXT NOT NULL,
  source_doc_type TEXT NOT NULL,
  source_doc_id INTEGER,
  description TEXT NOT NULL,
  is_posted INTEGER NOT NULL DEFAULT 1,
  created_by TEXT NOT NULL,
  created_at INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS journal_lines (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  journal_id INTEGER NOT NULL,
  account_code TEXT NOT NULL,
  debit_minor INTEGER NOT NULL DEFAULT 0,
  credit_minor INTEGER NOT NULL DEFAULT 0,
  currency_code TEXT NOT NULL,
  amount_base_minor INTEGER NOT NULL DEFAULT 0,
  memo TEXT,
  FOREIGN KEY (journal_id) REFERENCES journal_entries(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS monthly_closures (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  fiscal_year TEXT NOT NULL,
  month_no INTEGER NOT NULL,
  branch_id INTEGER,
  is_locked INTEGER NOT NULL DEFAULT 1,
  locked_by TEXT NOT NULL,
  locked_at INTEGER NOT NULL,
  UNIQUE(fiscal_year, month_no, branch_id)
);

CREATE TABLE IF NOT EXISTS users (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  username TEXT NOT NULL UNIQUE,
  password_hash TEXT NOT NULL,
  full_name TEXT NOT NULL,
  role TEXT NOT NULL DEFAULT 'USER',
  is_active INTEGER NOT NULL DEFAULT 1
);

CREATE TABLE IF NOT EXISTS permissions (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  role TEXT NOT NULL,
  screen_key TEXT NOT NULL,
  can_add INTEGER NOT NULL DEFAULT 0,
  can_edit INTEGER NOT NULL DEFAULT 0,
  can_delete INTEGER NOT NULL DEFAULT 0,
  can_post INTEGER NOT NULL DEFAULT 0,
  can_unpost INTEGER NOT NULL DEFAULT 0,
  can_print INTEGER NOT NULL DEFAULT 1,
  can_unlock INTEGER NOT NULL DEFAULT 0,
  UNIQUE(role, screen_key)
);

CREATE TABLE IF NOT EXISTS audit_logs (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  action_type TEXT NOT NULL,
  entity_type TEXT NOT NULL,
  entity_id TEXT NOT NULL,
  details TEXT NOT NULL,
  username TEXT NOT NULL,
  created_at INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS license_state (
  id INTEGER PRIMARY KEY CHECK (id = 1),
  device_id TEXT NOT NULL,
  license_type TEXT NOT NULL DEFAULT 'TRIAL',
  issued_at INTEGER NOT NULL,
  expires_at INTEGER,
  max_ops INTEGER,
  used_ops INTEGER NOT NULL DEFAULT 0,
  signature TEXT,
  last_seen_ts INTEGER NOT NULL,
  is_blocked INTEGER NOT NULL DEFAULT 0
);

CREATE INDEX IF NOT EXISTS idx_doc_header_date ON documents_header(doc_date, doc_type);
CREATE INDEX IF NOT EXISTS idx_doc_lines_doc ON document_lines(document_id);
CREATE INDEX IF NOT EXISTS idx_journal_lines_acc ON journal_lines(account_code);
CREATE INDEX IF NOT EXISTS idx_stock_branch_item ON stock_balances(branch_id, item_id);
CREATE INDEX IF NOT EXISTS idx_audit_created ON audit_logs(created_at);
''';
}
