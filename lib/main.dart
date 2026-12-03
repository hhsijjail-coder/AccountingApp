import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'package:intl/intl.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'دفتر الحسابات',
      theme: ThemeData(
        primarySwatch: Colors.blue,
        fontFamily: 'Cairo',
      ),
      locale: const Locale('ar', 'SA'),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Database? _database;
  List<Map<String, dynamic>> _transactions = [];

  double _totalSales = 0;
  double _totalPurchases = 0;
  double _totalExpenses = 0;
  double _netProfit = 0;
  double _cashBalance = 0;

  @override
  void initState() {
    super.initState();
    _initDatabase();
  }

  Future<void> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'accounting.db');
    _database = await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE transactions(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            type TEXT,
            amount REAL,
            paymentMethod TEXT,
            date TEXT
          )
        ''');
      },
    );
    _loadData();
  }

  Future<void> _loadData() async {
    if (_database == null) return;
    final data = await _database!.query('transactions');
    _calculateTotals(data);
    setState(() {
      _transactions = data;
    });
  }

  void _calculateTotals(List<Map<String, dynamic>> data) {
    double sales = 0;
    double purchases = 0;
    double expenses = 0;
    double withdrawals = 0;

    for (var row in data) {
      double amount = row['amount'] ?? 0;
      String type = row['type'] ?? '';

      if (type == 'مبيعات') sales += amount;
      if (type == 'مشتريات') purchases += amount;
      if (type == 'مصاريف') expenses += amount;
      if (type == 'سحب مالك' || type == 'سلفة موظف') withdrawals += amount;
    }

    setState(() {
      _totalSales = sales;
      _totalPurchases = purchases;
      _totalExpenses = expenses;
      _netProfit = sales - purchases - expenses;
      _cashBalance = sales - purchases - expenses - withdrawals;
    });
  }

  Future<void> _addTransaction(String type, double amount, String paymentMethod) async {
    if (_database == null) return;
    await _database!.insert('transactions', {
      'type': type,
      'amount': amount,
      'paymentMethod': paymentMethod,
      'date': DateFormat('yyyy-MM-dd').format(DateTime.now()),
    });
    _loadData();
  }

  void _showAddDialog() {
    String selectedType = 'مبيعات';
    String selectedPayment = 'نقدي';
    final TextEditingController amountController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('إضافة حركة جديدة'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                value: selectedType,
                items: ['مبيعات', 'مشتريات', 'مصاريف', 'سحب مالك', 'سلفة موظف']
                    .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                    .toList(),
                onChanged: (val) => selectedType = val!,
                decoration: const InputDecoration(labelText: 'نوع الحركة'),
              ),
              TextField(
                controller: amountController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'المبلغ'),
              ),
              DropdownButtonFormField<String>(
                value: selectedPayment,
                items: ['نقدي', 'بنك']
                    .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                    .toList(),
                onChanged: (val) => selectedPayment = val!,
                decoration: const InputDecoration(labelText: 'طريقة الدفع'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('إلغاء'),
            ),
            ElevatedButton(
              onPressed: () {
                double amount = double.tryParse(amountController.text) ?? 0;
                if (amount > 0) {
                  _addTransaction(selectedType, amount, selectedPayment);
                  Navigator.pop(context);
                }
              },
              child: const Text('حفظ'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('دفتر الحسابات'),
        backgroundColor: Colors.blue.shade800,
        foregroundColor: Colors.white,
      ),
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: Column(
          children: [
            Card(
              margin: const EdgeInsets.all(10),
              child: Padding(
                padding: const EdgeInsets.all(15),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('صافي الربح: ${_netProfit.toStringAsFixed(2)}', style: TextStyle(fontSize: 18, color: _netProfit >= 0 ? Colors.green : Colors.red, fontWeight: FontWeight.bold)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('رصيد الخزينة: ${_cashBalance.toStringAsFixed(2)}', style: const TextStyle(fontSize: 16)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: _transactions.length,
                itemBuilder: (context, index) {
                  final tx = _transactions[index];
                  return ListTile(
                    leading: Icon(
                      tx['type'] == 'مبيعات' ? Icons.arrow_upward : Icons.arrow_downward,
                      color: tx['type'] == 'مبيعات' ? Colors.green : Colors.red,
                    ),
                    title: Text('${tx['type']} - ${tx['amount']}'),
                    subtitle: Text('${tx['date']} | ${tx['paymentMethod']}'),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddDialog,
        child: const Icon(Icons.add),
      ),
    );
  }
}
