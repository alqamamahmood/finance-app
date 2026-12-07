import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

// ---------------------------------------------------------------------------
// Finance App — Personal (zaati) aur Dukaan ka hisaab (Roman Urdu UI)
// Dark + gold theme. Sab data phone mein hi save hota hai (SQLite).
// ---------------------------------------------------------------------------

const Color kBlack = Color(0xFF0B0B0D);
const Color kSurface = Color(0xFF16161A);
const Color kSurface2 = Color(0xFF1F1F24);
const Color kGold = Color(0xFFC9A227);
const Color kGoldLight = Color(0xFFE8C766);
const Color kText = Color(0xFFF5F1E6);
const Color kMuted = Color(0xFF9A968C);
const Color kRed = Color(0xFFE5534B);
const Color kGreen = Color(0xFF57AB5A);

const List<String> kMethods = [
  'Cash',
  'Easypaisa',
  'JazzCash',
  'Bank',
  'COD',
];

const List<String> kPersonalCategories = [
  'Khana',
  'Kiraya',
  'Bijli',
  'Phone/Internet',
  'Safar',
  'Tankhwah',
  'Kapre',
  'Sehat',
  'Dusra',
];

const List<String> kDukaanCategories = [
  'Sale',
  'Khareedari',
  'Courier',
  'Delivery',
  'Packing',
  'Ads',
  'Kiraya',
  'Bijli',
  'Tankhwah',
  'Dusra',
];

final NumberFormat _rsFormat = NumberFormat('#,##0', 'en_US');
String rs(num v) => 'Rs ${_rsFormat.format(v)}';

String dateKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String monthKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}';

String prettyDate(DateTime d) => DateFormat('d MMM yyyy').format(d);

String prettyMonth(String mk) {
  final parts = mk.split('-');
  final y = int.parse(parts[0]);
  final m = int.parse(parts[1]);
  return DateFormat('MMMM yyyy').format(DateTime(y, m));
}

// ---------------------------------------------------------------------------
// Model
// ---------------------------------------------------------------------------

class Entry {
  final int? id;
  final String section; // 'personal' | 'dukaan'
  final String kind; // 'income' | 'expense'
  final double amount;
  final String category;
  final DateTime date;
  final String method;
  final String note;

  Entry({
    this.id,
    required this.section,
    required this.kind,
    required this.amount,
    required this.category,
    required this.date,
    required this.method,
    this.note = '',
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'section': section,
        'kind': kind,
        'amount': amount,
        'category': category,
        'date': dateKey(date),
        'method': method,
        'note': note,
      };

  factory Entry.fromMap(Map<String, dynamic> m) => Entry(
        id: m['id'] as int?,
        section: m['section'] as String,
        kind: m['kind'] as String,
        amount: (m['amount'] as num).toDouble(),
        category: m['category'] as String,
        date: DateTime.parse(m['date'] as String),
        method: m['method'] as String,
        note: (m['note'] as String?) ?? '',
      );
}

// ---------------------------------------------------------------------------
// Database (phone mein local SQLite)
// ---------------------------------------------------------------------------

class FinanceDb {
  static Database? _db;

  static Future<Database> get db async {
    if (_db != null) return _db!;
    final dir = await getDatabasesPath();
    _db = await openDatabase(
      p.join(dir, 'finance_app.db'),
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE entries(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            section TEXT NOT NULL,
            kind TEXT NOT NULL,
            amount REAL NOT NULL,
            category TEXT NOT NULL,
            date TEXT NOT NULL,
            method TEXT NOT NULL,
            note TEXT NOT NULL DEFAULT ''
          )
        ''');
        await db.execute('''
          CREATE TABLE settings(
            key TEXT PRIMARY KEY,
            value TEXT NOT NULL
          )
        ''');
      },
    );
    return _db!;
  }

  static Future<List<Entry>> getEntries(String section) async {
    final d = await db;
    final rows = await d.query(
      'entries',
      where: 'section = ?',
      whereArgs: [section],
      orderBy: 'date DESC, id DESC',
    );
    return rows.map(Entry.fromMap).toList();
  }

  static Future<int> insertEntry(Entry e) async {
    final d = await db;
    return d.insert('entries', e.toMap());
  }

  static Future<int> updateEntry(Entry e) async {
    final d = await db;
    return d.update(
      'entries',
      e.toMap(),
      where: 'id = ?',
      whereArgs: [e.id],
    );
  }

  static Future<int> deleteEntry(int id) async {
    final d = await db;
    return d.delete('entries', where: 'id = ?', whereArgs: [id]);
  }

  static Future<double> getOpeningBalance(String section) async {
    final d = await db;
    final rows = await d.query(
      'settings',
      where: 'key = ?',
      whereArgs: ['opening_$section'],
    );
    if (rows.isEmpty) return 0;
    return double.tryParse(rows.first['value'] as String) ?? 0;
  }

  static Future<void> setOpeningBalance(String section, double v) async {
    final d = await db;
    await d.insert(
      'settings',
      {'key': 'opening_$section', 'value': v.toString()},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}

// ---------------------------------------------------------------------------
// App
// ---------------------------------------------------------------------------

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const FinanceApp());
}

class FinanceApp extends StatelessWidget {
  const FinanceApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Finance App',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: kBlack,
        primaryColor: kGold,
        colorScheme: const ColorScheme.dark(
          primary: kGold,
          secondary: kGoldLight,
          surface: kSurface,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: kBlack,
          foregroundColor: kText,
          elevation: 0,
        ),
        cardColor: kSurface,
        dividerColor: const Color(0xFF2A2A30),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: kSurface2,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
          labelStyle: const TextStyle(color: kMuted),
          hintStyle: const TextStyle(color: kMuted),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: kGold,
            foregroundColor: Colors.black,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
        ),
        floatingActionButtonTheme: const FloatingActionButtonThemeData(
          backgroundColor: kGold,
          foregroundColor: Colors.black,
        ),
        tabBarTheme: const TabBarThemeData(
          labelColor: kGoldLight,
          unselectedLabelColor: kMuted,
          indicatorColor: kGold,
        ),
      ),
      home: const HomePage(),
    );
  }
}

// ---------------------------------------------------------------------------
// Home — Personal / Dukaan tabs
// ---------------------------------------------------------------------------

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
    with SingleTickerProviderStateMixin {
  late final TabController _tab;
  final Map<String, List<Entry>> _entries = {'personal': [], 'dukaan': []};
  final Map<String, double> _opening = {'personal': 0, 'dukaan': 0};
  bool _loading = true;

  String get _section => _tab.index == 0 ? 'personal' : 'dukaan';

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 2, vsync: this);
    _tab.addListener(() {
      if (!_tab.indexIsChanging) setState(() {});
    });
    _reload();
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    final personal = await FinanceDb.getEntries('personal');
    final dukaan = await FinanceDb.getEntries('dukaan');
    final op = await FinanceDb.getOpeningBalance('personal');
    final od = await FinanceDb.getOpeningBalance('dukaan');
    if (!mounted) return;
    setState(() {
      _entries['personal'] = personal;
      _entries['dukaan'] = dukaan;
      _opening['personal'] = op;
      _opening['dukaan'] = od;
      _loading = false;
    });
  }

  double _balance(String section) {
    var b = _opening[section] ?? 0;
    for (final e in _entries[section]!) {
      b += e.kind == 'income' ? e.amount : -e.amount;
    }
    return b;
  }

  Future<void> _openAddEdit({Entry? existing}) async {
    final changed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: kSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => AddEditSheet(section: _section, existing: existing),
    );
    if (changed == true) _reload();
  }

  Future<void> _editOpeningBalance() async {
    final ctrl = TextEditingController(
      text: (_opening[_section] ?? 0) == 0
          ? ''
          : (_opening[_section] ?? 0).toStringAsFixed(0),
    );
    final v = await showDialog<double>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: kSurface,
        title: const Text('Shuruati Balance'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(
            labelText: 'Rakam (Rs)',
            hintText: '0',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel', style: TextStyle(color: kMuted)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(
              context,
              double.tryParse(ctrl.text.trim()) ?? 0,
            ),
            child: const Text('Save Karein'),
          ),
        ],
      ),
    );
    if (v != null) {
      await FinanceDb.setOpeningBalance(_section, v);
      _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Finance App',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.account_balance_wallet_outlined),
            tooltip: 'Shuruati Balance',
            onPressed: _editOpeningBalance,
          ),
        ],
        bottom: TabBar(
          controller: _tab,
          tabs: const [
            Tab(text: 'Personal'),
            Tab(text: 'Dukaan'),
          ],
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: kGold))
          : TabBarView(
              controller: _tab,
              children: [
                SectionPage(
                  section: 'personal',
                  entries: _entries['personal']!,
                  balance: _balance('personal'),
                  onAdd: () => _openAddEdit(),
                  onEdit: (e) => _openAddEdit(existing: e),
                  onChanged: _reload,
                ),
                SectionPage(
                  section: 'dukaan',
                  entries: _entries['dukaan']!,
                  balance: _balance('dukaan'),
                  onAdd: () => _openAddEdit(),
                  onEdit: (e) => _openAddEdit(existing: e),
                  onChanged: _reload,
                ),
              ],
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openAddEdit(),
        icon: const Icon(Icons.add),
        label: const Text('Add Karein'),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// One section (Personal ya Dukaan)
// ---------------------------------------------------------------------------

class SectionPage extends StatefulWidget {
  final String section;
  final List<Entry> entries;
  final double balance;
  final VoidCallback onAdd;
  final void Function(Entry) onEdit;
  final VoidCallback onChanged;

  const SectionPage({
    super.key,
    required this.section,
    required this.entries,
    required this.balance,
    required this.onAdd,
    required this.onEdit,
    required this.onChanged,
  });

  @override
  State<SectionPage> createState() => _SectionPageState();
}

class _SectionPageState extends State<SectionPage> {
  String _query = '';
  String? _viewMonth; // null = is mahine ki entries

  List<Entry> get _monthEntries {
    final mk = _viewMonth ?? monthKey(DateTime.now());
    return widget.entries.where((e) => monthKey(e.date) == mk).toList();
  }

  List<Entry> get _filtered {
    final list = _monthEntries;
    if (_query.trim().isEmpty) return list;
    final q = _query.trim().toLowerCase();
    return list
        .where(
          (e) =>
              e.category.toLowerCase().contains(q) ||
              e.note.toLowerCase().contains(q) ||
              e.method.toLowerCase().contains(q) ||
              e.amount.toStringAsFixed(0).contains(q),
        )
        .toList();
  }

  double _sum(List<Entry> list, String kind) => list
      .where((e) => e.kind == kind)
      .fold<double>(0, (s, e) => s + e.amount);

  List<String> get _months {
    final s = <String>{};
    for (final e in widget.entries) {
      s.add(monthKey(e.date));
    }
    final list = s.toList()..sort((a, b) => b.compareTo(a));
    return list;
  }

  Map<String, double> get _categoryTotals {
    final map = <String, double>{};
    for (final e in _monthEntries.where((e) => e.kind == 'expense')) {
      map[e.category] = (map[e.category] ?? 0) + e.amount;
    }
    return map;
  }

  Future<void> _delete(Entry e) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: kSurface,
        title: const Text('Delete karein?'),
        content: Text('${e.category} — ${rs(e.amount)}'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel', style: TextStyle(color: kMuted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: kRed),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (ok == true) {
      await FinanceDb.deleteEntry(e.id!);
      widget.onChanged();
    }
  }

  @override
  Widget build(BuildContext context) {
    final month = _monthEntries;
    final income = _sum(month, 'income');
    final expense = _sum(month, 'expense');
    final saving = income - expense;
    final isCurrentMonth = _viewMonth == null;
    final catTotals = _categoryTotals;
    final maxCat = catTotals.values.isEmpty
        ? 1.0
        : catTotals.values.reduce((a, b) => a > b ? a : b);

    return RefreshIndicator(
      color: kGold,
      onRefresh: () async => widget.onChanged(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
        children: [
          // Balance card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF2A2113), Color(0xFF1A150A)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: kGold.withValues(alpha: 0.4)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Maujooda Balance', style: TextStyle(color: kMuted)),
                const SizedBox(height: 4),
                Text(
                  rs(widget.balance),
                  style: const TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                    color: kGoldLight,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  isCurrentMonth
                      ? 'Is mahine ka hisaab'
                      : prettyMonth(_viewMonth!),
                  style: const TextStyle(color: kMuted),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Month summary
          Row(
            children: [
              _statCard('Aamdani', income, kGreen, flex: 1),
              const SizedBox(width: 8),
              _statCard('Kharcha', expense, kRed, flex: 1),
              const SizedBox(width: 8),
              _statCard('Bachat', saving, saving >= 0 ? kGoldLight : kRed,
                  flex: 1),
            ],
          ),
          const SizedBox(height: 20),
          // Category-wise kharcha (is mahine)
          if (catTotals.isNotEmpty) ...[
            const Text(
              'Category ke hisab se kharcha',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            ...catTotals.entries.map((c) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(c.key),
                        Text(rs(c.value),
                            style: const TextStyle(color: kMuted)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: c.value / maxCat,
                        backgroundColor: kSurface2,
                        color: kGold,
                        minHeight: 6,
                      ),
                    ),
                  ],
                ),
              );
            }),
            const SizedBox(height: 20),
          ],
          // Month selector + search
          Row(
            children: [
              Expanded(
                child: Text(
                  isCurrentMonth
                      ? 'Is mahine ki entries'
                      : prettyMonth(_viewMonth!),
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
              if (!isCurrentMonth)
                TextButton(
                  onPressed: () => setState(() => _viewMonth = null),
                  child: const Text('Is mahina',
                      style: TextStyle(color: kGoldLight)),
                ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            decoration: const InputDecoration(
              hintText: 'Talash karein...',
              prefixIcon: Icon(Icons.search, color: kMuted),
            ),
            onChanged: (v) => setState(() => _query = v),
          ),
          const SizedBox(height: 12),
          // Entries
          if (_filtered.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text(
                  'Koi entry nahi hai.\nNeeche + Add Karein se shuru karein.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: kMuted),
                ),
              ),
            )
          else
            ..._filtered.map(
              (e) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: e.kind == 'income'
                        ? kGreen.withValues(alpha: 0.2)
                        : kRed.withValues(alpha: 0.2),
                    child: Icon(
                      e.kind == 'income'
                          ? Icons.arrow_downward
                          : Icons.arrow_upward,
                      color: e.kind == 'income' ? kGreen : kRed,
                    ),
                  ),
                  title: Text(e.category),
                  subtitle: Text(
                    '${prettyDate(e.date)} • ${e.method}'
                    '${e.note.isNotEmpty ? ' • ${e.note}' : ''}',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${e.kind == 'income' ? '+' : '-'} ${rs(e.amount)}',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: e.kind == 'income' ? kGreen : kRed,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline,
                            color: kMuted, size: 20),
                        onPressed: () => _delete(e),
                      ),
                    ],
                  ),
                  onTap: () => widget.onEdit(e),
                ),
              ),
            ),
          // Monthly history
          if (_months.length > 1) ...[
            const SizedBox(height: 20),
            const Text(
              'Mahine ka hisaab (history)',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            ..._months.map((mk) {
              final me = widget.entries
                  .where((e) => monthKey(e.date) == mk)
                  .toList();
              final mi = _sum(me, 'income');
              final mx = _sum(me, 'expense');
              final selected = (_viewMonth ?? monthKey(DateTime.now())) == mk;
              return Card(
                color: selected ? kSurface2 : kSurface,
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text(prettyMonth(mk)),
                  subtitle: Text(
                    'Aamdani ${rs(mi)}  •  Kharcha ${rs(mx)}',
                    style: const TextStyle(color: kMuted),
                  ),
                  trailing: Text(
                    rs(mi - mx),
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: (mi - mx) >= 0 ? kGreen : kRed,
                    ),
                  ),
                  onTap: () => setState(() => _viewMonth = mk),
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  Widget _statCard(String label, double value, Color color,
      {required int flex}) {
    return Expanded(
      flex: flex,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: kSurface,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(label, style: const TextStyle(color: kMuted, fontSize: 12)),
            const SizedBox(height: 4),
            Text(
              rs(value),
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: color,
                fontSize: 14,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Add / Edit entry sheet
// ---------------------------------------------------------------------------

class AddEditSheet extends StatefulWidget {
  final String section;
  final Entry? existing;

  const AddEditSheet({super.key, required this.section, this.existing});

  @override
  State<AddEditSheet> createState() => _AddEditSheetState();
}

class _AddEditSheetState extends State<AddEditSheet> {
  final _formKey = GlobalKey<FormState>();
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  String _kind = 'expense';
  late String _category;
  DateTime _date = DateTime.now();
  String _method = 'Cash';

  List<String> get _categories => widget.section == 'personal'
      ? kPersonalCategories
      : kDukaanCategories;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _kind = e.kind;
      _category = e.category;
      _date = e.date;
      _method = e.method;
      _amountCtrl.text = e.amount.toStringAsFixed(0);
      _noteCtrl.text = e.note;
    } else {
      _category = _categories.first;
    }
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.dark(primary: kGold),
        ),
        child: child!,
      ),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final amount = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    final entry = Entry(
      id: widget.existing?.id,
      section: widget.section,
      kind: _kind,
      amount: amount,
      category: _category,
      date: _date,
      method: _method,
      note: _noteCtrl.text.trim(),
    );
    if (widget.existing == null) {
      await FinanceDb.insertEntry(entry);
    } else {
      await FinanceDb.updateEntry(entry);
    }
    if (mounted) Navigator.pop(context, true);
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: kSurface,
        title: const Text('Delete karein?'),
        content: Text(
            '${widget.existing!.category} — ${rs(widget.existing!.amount)}'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel', style: TextStyle(color: kMuted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: kRed),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (ok == true) {
      await FinanceDb.deleteEntry(widget.existing!.id!);
      if (mounted) Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                isEdit ? 'Entry badlein' : 'Nayi entry',
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              // Aamdani / Kharcha toggle
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(
                    value: 'income',
                    label: Text('Aamdani'),
                    icon: Icon(Icons.arrow_downward),
                  ),
                  ButtonSegment(
                    value: 'expense',
                    label: Text('Kharcha'),
                    icon: Icon(Icons.arrow_upward),
                  ),
                ],
                selected: {_kind},
                onSelectionChanged: (s) => setState(() => _kind = s.first),
                style: SegmentedButton.styleFrom(
                  selectedBackgroundColor: kGold.withValues(alpha: 0.25),
                  selectedForegroundColor: kGoldLight,
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _amountCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'Rakam (Rs)',
                  hintText: '5000',
                  prefixIcon: Icon(Icons.attach_money, color: kMuted),
                ),
                validator: (v) {
                  final n = double.tryParse((v ?? '').trim());
                  if (n == null || n <= 0) return 'Sahi rakam likhein';
                  return null;
                },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _category,
                decoration: const InputDecoration(
                  labelText: 'Category',
                  prefixIcon: Icon(Icons.category, color: kMuted),
                ),
                items: _categories
                    .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _category = v);
                },
              ),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading:
                    const Icon(Icons.calendar_today, color: kMuted, size: 20),
                title: const Text('Tareekh'),
                subtitle: Text(prettyDate(_date)),
                trailing: const Icon(Icons.edit, color: kMuted, size: 18),
                onTap: _pickDate,
              ),
              DropdownButtonFormField<String>(
                initialValue: _method,
                decoration: const InputDecoration(
                  labelText: 'Payment method',
                  prefixIcon: Icon(Icons.payment, color: kMuted),
                ),
                items: kMethods
                    .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _method = v);
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _noteCtrl,
                decoration: const InputDecoration(
                  labelText: 'Note (optional)',
                  hintText: 'Kis cheez ke liye...',
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: _save,
                child: Text(isEdit ? 'Save Karein' : 'Add Karein'),
              ),
              if (isEdit) ...[
                const SizedBox(height: 8),
                TextButton(
                  onPressed: _delete,
                  child: const Text('Entry delete karein',
                      style: TextStyle(color: kRed)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
