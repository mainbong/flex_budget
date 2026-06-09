import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/utils/budget_calculator.dart' as model;
import '../../core/utils/clipboard_parser.dart';
import 'budget_state.dart';

class BudgetCalendarView extends ConsumerStatefulWidget {
  const BudgetCalendarView({super.key});

  @override
  ConsumerState<BudgetCalendarView> createState() => _BudgetCalendarViewState();
}

class _BudgetCalendarViewState extends ConsumerState<BudgetCalendarView> with WidgetsBindingObserver {
  final currencyFormat = NumberFormat.simpleCurrency(locale: 'ko_KR', decimalDigits: 0);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Initial check on startup
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkClipboard();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkClipboard();
    }
  }

  Future<void> _checkClipboard() async {
    final clipboardData = await Clipboard.getData(Clipboard.kTextPlain);
    if (clipboardData == null || clipboardData.text == null) return;

    final parsed = ClipboardParser.parse(clipboardData.text!);
    if (parsed != null) {
      // Clear clipboard so we don't prompt repeatedly
      await Clipboard.setData(const ClipboardData(text: ''));

      if (mounted) {
        _showQuickAddDialog(parsed);
      }
    }
  }

  void _showQuickAddDialog(ParsedTransaction parsed) {
    final amountController = TextEditingController(text: parsed.amount.toStringAsFixed(0));
    final categoryController = TextEditingController(text: parsed.category);
    final memoController = TextEditingController(text: parsed.memo);
    DateTime selectedDate = parsed.date;

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Row(
            children: const [
              Icon(Icons.content_paste, color: Colors.blueAccent),
              SizedBox(width: 8),
              Text('클립보드 승인문자 감지'),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('복사된 카드 결제 문자가 감지되었습니다. 지출로 바로 등록하시겠습니까?'),
                const SizedBox(height: 16),
                TextField(
                  controller: amountController,
                  decoration: const InputDecoration(labelText: '금액 (원)'),
                  keyboardType: TextInputType.number,
                ),
                TextField(
                  controller: memoController,
                  decoration: const InputDecoration(labelText: '가맹점/메모'),
                ),
                TextField(
                  controller: categoryController,
                  decoration: const InputDecoration(labelText: '카테고리'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('취소'),
            ),
            ElevatedButton(
              onPressed: () {
                final amt = double.tryParse(amountController.text) ?? 0;
                if (amt > 0) {
                  ref.read(transactionsProvider(DateTime(selectedDate.year, selectedDate.month)).notifier)
                      .addTransaction(amt, selectedDate, categoryController.text, memoController.text);
                }
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('소비 내역이 등록되었습니다.')),
                );
              },
              child: const Text('등록'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final selectedMonth = ref.watch(selectedMonthProvider);
    final budgetsAsync = ref.watch(monthlyBudgetsProvider);
    final incomeAsync = ref.watch(incomeProvider);
    final fixedExpensesAsync = ref.watch(fixedExpensesProvider);

    return Scaffold(
      backgroundColor: const Color(0xFF0F172A), // Premium Dark Mode background
      appBar: AppBar(
        title: const Text(
          'FlexBudget 가용 가계부',
          style: TextStyle(fontWeight: FontWeight.w800, color: Colors.white),
        ),
        backgroundColor: const Color(0xFF1E293B),
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.settings, color: Colors.white),
            onPressed: () => _showConfigDialog(context),
          ),
        ],
      ),
      body: budgetsAsync.when(
        data: (budgets) {
          if (budgets.isEmpty) {
            return _buildEmptyState(context);
          }
          return Column(
            children: [
              _buildSummaryBanner(selectedMonth, incomeAsync.value, fixedExpensesAsync.value ?? [], budgets),
              _buildMonthNavigator(selectedMonth),
              _buildWeekdayHeader(),
              Expanded(
                child: _buildCalendarGrid(selectedMonth, budgets),
              ),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator(color: Colors.blueAccent)),
        error: (err, stack) => Center(
          child: Text('에러 발생: $err', style: const TextStyle(color: Colors.redAccent)),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showAddTransactionDialog(context, DateTime.now()),
        backgroundColor: const Color(0xFF2563EB),
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.account_balance_wallet, size: 72, color: Colors.blueGrey),
            const SizedBox(height: 16),
            const Text(
              '월 소득 설정이 필요합니다!',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white),
            ),
            const SizedBox(height: 8),
            const Text(
              '하루 가용 금액을 계산하기 위해 월 소득과 수입일을 설정해주세요.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.blueGrey),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () => _showConfigDialog(context),
              icon: const Icon(Icons.settings),
              label: const Text('소득/고정비 설정하기'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2563EB),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryBanner(
    DateTime selectedMonth,
    model.FixedExpense? income,
    List<model.FixedExpense> fixedExpenses,
    List<model.DailyBudget> budgets,
  ) {
    if (income == null) return const SizedBox.shrink();

    final totalFixed = fixedExpenses.fold<double>(0, (sum, item) => sum + item.amount);
    final variableBudgetPool = (income.amount * 0.5) - totalFixed;

    final totalVariableSpent = budgets.fold<double>(0, (sum, item) => sum + item.actualVariableSpend);
    final remainingPool = variableBudgetPool - totalVariableSpent;

    return Container(
      margin: const EdgeInsets.all(12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF334155), width: 1),
        boxShadow: const [
          BoxShadow(
            color: Colors.black26,
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildSummaryItem('월 수입 (50% 가용)', currencyFormat.format(income.amount * 0.5), Colors.blueAccent),
              _buildSummaryItem('총 고정비', currencyFormat.format(totalFixed), Colors.orangeAccent),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(color: Color(0xFF334155), height: 1),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildSummaryItem('한달 가용액', currencyFormat.format(variableBudgetPool), Colors.white),
              _buildSummaryItem('지출 총액', currencyFormat.format(totalVariableSpent), Colors.redAccent),
              _buildSummaryItem(
                '남은 예산',
                currencyFormat.format(remainingPool),
                remainingPool >= 0 ? Colors.greenAccent : Colors.redAccent,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryItem(String label, String value, Color valueColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8))),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: valueColor),
        ),
      ],
    );
  }

  Widget _buildMonthNavigator(DateTime selectedMonth) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back_ios, color: Colors.white, size: 18),
            onPressed: () {
              ref.read(selectedMonthProvider.notifier).state = DateTime(selectedMonth.year, selectedMonth.month - 1, 1);
            },
          ),
          Text(
            DateFormat('yyyy년 MM월').format(selectedMonth),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
          ),
          IconButton(
            icon: const Icon(Icons.arrow_forward_ios, color: Colors.white, size: 18),
            onPressed: () {
              ref.read(selectedMonthProvider.notifier).state = DateTime(selectedMonth.year, selectedMonth.month + 1, 1);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildWeekdayHeader() {
    final weekdays = ['일', '월', '화', '수', '목', '금', '토'];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 8.0),
      child: Row(
        children: weekdays.map((day) {
          final isWeekend = day == '일' || day == '토';
          return Expanded(
            child: Text(
              day,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: isWeekend ? (day == '일' ? Colors.redAccent : Colors.blueAccent) : const Color(0xFF64748B),
                fontWeight: FontWeight.bold,
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildCalendarGrid(DateTime selectedMonth, List<model.DailyBudget> budgets) {
    final firstDayOfWeek = DateTime(selectedMonth.year, selectedMonth.month, 1).weekday;
    final offset = firstDayOfWeek == 7 ? 0 : firstDayOfWeek; // Sunday = 0
    final daysInMonth = budgets.length;

    final totalCells = offset + daysInMonth;
    final rowsCount = (totalCells / 7).ceil();

    return GridView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 8.0),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 7,
        childAspectRatio: 0.75, // Taller cells to display multiple lines of text
        crossAxisSpacing: 4,
        mainAxisSpacing: 4,
      ),
      itemCount: rowsCount * 7,
      itemBuilder: (context, index) {
        if (index < offset || index >= offset + daysInMonth) {
          return const SizedBox.shrink(); // Empty cells
        }

        final dayIndex = index - offset;
        final dailyBudget = budgets[dayIndex];

        return _buildCalendarCell(context, dailyBudget);
      },
    );
  }

  Widget _buildCalendarCell(BuildContext context, model.DailyBudget db) {
    final isToday = db.date.year == DateTime.now().year &&
        db.date.month == DateTime.now().month &&
        db.date.day == DateTime.now().day;

    // Determine colors for 가용금액
    Color budgetBgColor;
    Color budgetTextColor;

    if (db.dailyAvailableBudget < 0) {
      budgetBgColor = const Color(0x33EF4444); // Red
      budgetTextColor = const Color(0xFFFCA5A5);
    } else if (db.dailyAvailableBudget <= 10000) {
      budgetBgColor = const Color(0x33F59E0B); // Yellow/Orange
      budgetTextColor = const Color(0xFFFDE047);
    } else {
      budgetBgColor = const Color(0x3310B981); // Green
      budgetTextColor = const Color(0xFFA7F3D0);
    }

    final hasFixedExpenses = db.fixedExpenses.isNotEmpty;
    final totalFixedOnDay = db.fixedExpenses.fold<double>(0, (sum, item) => sum + item.amount);

    return InkWell(
      onTap: () => _showCellDetailsDialog(context, db),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: const Color(0xFF1E293B),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isToday ? const Color(0xFF3B82F6) : const Color(0xFF334155),
            width: isToday ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // Day Number & Fixed Expense Indicators
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  db.day.toString(),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: isToday ? const Color(0xFF3B82F6) : Colors.white,
                  ),
                ),
                if (hasFixedExpenses)
                  const Tooltip(
                    message: '고정비 청구일',
                    child: Icon(Icons.notifications_active, size: 12, color: Colors.orangeAccent),
                  ),
              ],
            ),

            // Middle: Spend and Fixed info
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (totalFixedOnDay > 0)
                  Text(
                    '-${currencyFormat.format(totalFixedOnDay)}',
                    style: const TextStyle(fontSize: 8, color: Colors.orangeAccent, height: 1.2),
                    overflow: TextOverflow.ellipsis,
                  ),
                if (db.actualVariableSpend > 0)
                  Text(
                    '-${currencyFormat.format(db.actualVariableSpend)}',
                    style: const TextStyle(fontSize: 9, color: Colors.redAccent, height: 1.2, fontWeight: FontWeight.bold),
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),

            // Bottom: Dynamic Daily Available Budget (가용금액)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
              decoration: BoxDecoration(
                color: budgetBgColor,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                currencyFormat.format(db.dailyAvailableBudget),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 8.5,
                  fontWeight: FontWeight.w800,
                  color: budgetTextColor,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- DETAILS DIALOG ---

  void _showCellDetailsDialog(BuildContext context, model.DailyBudget db) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1E293B),
          title: Text(
            '${DateFormat('yyyy년 M월 d일').format(db.date)} 내역',
            style: const TextStyle(color: Colors.white),
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView(
              shrinkWrap: true,
              children: [
                // 가용비 정보 카드
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F172A),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFF334155)),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('오늘 기준 가용 금액', style: TextStyle(color: Color(0xFF94A3B8))),
                          Text(
                            currencyFormat.format(db.dailyAvailableBudget),
                            style: const TextStyle(color: Colors.greenAccent, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('오늘 쓴 가용비', style: TextStyle(color: Color(0xFF94A3B8))),
                          Text(
                            currencyFormat.format(db.actualVariableSpend),
                            style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('오늘 남은 잔액', style: TextStyle(color: Color(0xFF94A3B8))),
                          Text(
                            currencyFormat.format(db.netBalance),
                            style: TextStyle(
                              color: db.netBalance >= 0 ? Colors.greenAccent : Colors.redAccent,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // 예정된 고정비 목록
                if (db.fixedExpenses.isNotEmpty) ...[
                  const Text('📅 예정된 고정비', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.orangeAccent)),
                  const SizedBox(height: 8),
                  ...db.fixedExpenses.map((fe) => ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(fe.name, style: const TextStyle(color: Colors.white)),
                        trailing: Text(
                          currencyFormat.format(fe.amount),
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                        ),
                      )),
                  const SizedBox(height: 16),
                ],

                // 지출 내역 목록
                const Text('🛍️ 변동 소비 내역', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.blueAccent)),
                const SizedBox(height: 8),
                Consumer(
                  builder: (context, ref, child) {
                    final txsAsync = ref.watch(transactionsProvider(DateTime(db.date.year, db.date.month)));
                    return txsAsync.when(
                      data: (txs) {
                        final todayTxs = txs.where((t) => t.date.day == db.day).toList();
                        if (todayTxs.isEmpty) {
                          return const Padding(
                            padding: EdgeInsets.symmetric(vertical: 12.0),
                            child: Text('소비 내역이 없습니다.', style: TextStyle(color: Color(0xFF64748B))),
                          );
                        }
                        return Column(
                          children: todayTxs
                              .map((tx) => ListTile(
                                    dense: true,
                                    contentPadding: EdgeInsets.zero,
                                    title: Text(tx.memo.isEmpty ? tx.category : tx.memo,
                                        style: const TextStyle(color: Colors.white)),
                                    subtitle: Text(tx.category, style: const TextStyle(color: Color(0xFF64748B))),
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          currencyFormat.format(tx.amount),
                                          style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold),
                                        ),
                                        IconButton(
                                          icon: const Icon(Icons.delete_outline, size: 18, color: Colors.redAccent),
                                          onPressed: () {
                                            ref.read(transactionsProvider(DateTime(db.date.year, db.date.month)).notifier)
                                                .deleteTransaction(tx.id);
                                            Navigator.pop(context);
                                          },
                                        ),
                                      ],
                                    ),
                                  ))
                              .toList(),
                        );
                      },
                      loading: () => const Center(child: CircularProgressIndicator()),
                      error: (err, s) => Text('로딩 실패: $err', style: const TextStyle(color: Colors.redAccent)),
                    );
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('닫기', style: TextStyle(color: Colors.white)),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                _showAddTransactionDialog(context, db.date);
              },
              child: const Text('지출 기록'),
            ),
          ],
        );
      },
    );
  }

  // --- ADD TRANSACTION DIALOG ---

  void _showAddTransactionDialog(BuildContext context, DateTime initialDate) {
    final amountController = TextEditingController();
    final memoController = TextEditingController();
    final categoryController = TextEditingController(text: '기타');
    DateTime selectedDate = initialDate;

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1E293B),
          title: const Text('새 지출 기록', style: TextStyle(color: Colors.white)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: amountController,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: '금액 (원)',
                    labelStyle: TextStyle(color: Color(0xFF94A3B8)),
                    enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Color(0xFF334155))),
                  ),
                  keyboardType: TextInputType.number,
                ),
                TextField(
                  controller: memoController,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: '가맹점 / 메모',
                    labelStyle: TextStyle(color: Color(0xFF94A3B8)),
                    enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Color(0xFF334155))),
                  ),
                ),
                TextField(
                  controller: categoryController,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: '카테고리 (식비, 쇼핑 등)',
                    labelStyle: TextStyle(color: Color(0xFF94A3B8)),
                    enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Color(0xFF334155))),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('취소', style: TextStyle(color: Colors.white)),
            ),
            ElevatedButton(
              onPressed: () {
                final amt = double.tryParse(amountController.text) ?? 0;
                if (amt > 0) {
                  ref.read(transactionsProvider(DateTime(selectedDate.year, selectedDate.month)).notifier)
                      .addTransaction(amt, selectedDate, categoryController.text, memoController.text);
                }
                Navigator.pop(context);
              },
              child: const Text('기록'),
            ),
          ],
        );
      },
    );
  }

  // --- CONFIG DIALOG (INCOME & FIXED EXPENSES) ---

  void _showConfigDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) {
        return const _ConfigDialogContent();
      },
    );
  }
}

class _ConfigDialogContent extends ConsumerStatefulWidget {
  const _ConfigDialogContent();

  @override
  ConsumerState<_ConfigDialogContent> createState() => _ConfigDialogContentState();
}

class _ConfigDialogContentState extends ConsumerState<_ConfigDialogContent> {
  final incomeController = TextEditingController();
  final paydayController = TextEditingController(text: '25');

  final feNameController = TextEditingController();
  final feAmountController = TextEditingController();
  final feDayController = TextEditingController(text: '10');

  final currencyFormat = NumberFormat.simpleCurrency(locale: 'ko_KR', decimalDigits: 0);

  @override
  void initState() {
    super.initState();
    // Pre-populate income if exists
    final income = ref.read(incomeProvider).value;
    if (income != null) {
      incomeController.text = income.amount.toStringAsFixed(0);
      paydayController.text = income.dayOfMonth.toString();
    }
  }

  @override
  Widget build(BuildContext context) {
    final fixedExpensesAsync = ref.watch(fixedExpensesProvider);

    return AlertDialog(
      backgroundColor: const Color(0xFF1E293B),
      title: const Text('수입 및 고정비 설정', style: TextStyle(color: Colors.white)),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // 1. Income Setup
              const Text('💵 고정 월 소득 설정',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.blueAccent)),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: incomeController,
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                        labelText: '월 실수령액 (원)',
                        labelStyle: TextStyle(color: Color(0xFF94A3B8)),
                        enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Color(0xFF334155))),
                      ),
                      keyboardType: TextInputType.number,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 1,
                    child: TextField(
                      controller: paydayController,
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                        labelText: '수입일 (일)',
                        labelStyle: TextStyle(color: Color(0xFF94A3B8)),
                        enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Color(0xFF334155))),
                      ),
                      keyboardType: TextInputType.number,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () {
                  final amt = double.tryParse(incomeController.text) ?? 0;
                  final day = int.tryParse(paydayController.text) ?? 25;
                  ref.read(incomeProvider.notifier).setIncome(amt, day);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('월 수입이 저장되었습니다.')),
                  );
                },
                style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 36)),
                child: const Text('수입 정보 저장'),
              ),
              const SizedBox(height: 24),

              // 2. Fixed Expenses Setup
              const Text('📅 고정비 등록',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.orangeAccent)),
              const SizedBox(height: 8),
              TextField(
                controller: feNameController,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: '고정비 명칭 (예: 월세, 통신비)',
                  labelStyle: TextStyle(color: Color(0xFF94A3B8)),
                  enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Color(0xFF334155))),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: feAmountController,
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                        labelText: '금액 (원)',
                        labelStyle: TextStyle(color: Color(0xFF94A3B8)),
                        enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Color(0xFF334155))),
                      ),
                      keyboardType: TextInputType.number,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 1,
                    child: TextField(
                      controller: feDayController,
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                        labelText: '청구일 (일)',
                        labelStyle: TextStyle(color: Color(0xFF94A3B8)),
                        enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Color(0xFF334155))),
                      ),
                      keyboardType: TextInputType.number,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () {
                  final name = feNameController.text.trim();
                  final amt = double.tryParse(feAmountController.text) ?? 0;
                  final day = int.tryParse(feDayController.text) ?? 10;
                  if (name.isNotEmpty && amt > 0) {
                    ref.read(fixedExpensesProvider.notifier).addFixedExpense(name, amt, day);
                    feNameController.clear();
                    feAmountController.clear();
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orangeAccent,
                  foregroundColor: Colors.black,
                  minimumSize: const Size(double.infinity, 36),
                ),
                child: const Text('고정비 추가'),
              ),
              const SizedBox(height: 16),

              // 3. Fixed Expenses List
              const Text('고정비 목록', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
              const SizedBox(height: 8),
              fixedExpensesAsync.when(
                data: (expenses) {
                  if (expenses.isEmpty) {
                    return const Text('등록된 고정비가 없습니다.', style: TextStyle(color: Color(0xFF64748B)));
                  }
                  return Column(
                    children: expenses
                        .map((fe) => ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              title: Text('${fe.name} (${fe.dayOfMonth}일)', style: const TextStyle(color: Colors.white)),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(currencyFormat.format(fe.amount),
                                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 18),
                                    onPressed: () {
                                      ref.read(fixedExpensesProvider.notifier).deleteFixedExpense(fe.id);
                                    },
                                  )
                                ],
                              ),
                            ))
                        .toList(),
                  );
                },
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (err, s) => Text('에러: $err', style: const TextStyle(color: Colors.redAccent)),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('닫기', style: TextStyle(color: Colors.white)),
        ),
      ],
    );
  }
}
