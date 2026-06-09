import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/utils/budget_calculator.dart' as model;
import '../../domain/repositories/budget_repository.dart';
import '../../data/repositories/budget_repository_impl.dart';

// 1. Repository Provider
final budgetRepositoryProvider = Provider<BudgetRepository>((ref) {
  return BudgetRepositoryImpl();
});

// 2. Selected Month/Year Provider (Defaults to current date)
final selectedMonthProvider = StateProvider<DateTime>((ref) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, 1);
});

// 3. Income Notifier
class IncomeNotifier extends AsyncNotifier<model.FixedExpense?> {
  @override
  Future<model.FixedExpense?> build() async {
    final repo = ref.watch(budgetRepositoryProvider);
    return repo.getIncome();
  }

  Future<void> setIncome(double amount, int payday) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final repo = ref.read(budgetRepositoryProvider);
      final newIncome = model.FixedExpense(
        id: 'income_id',
        name: 'Monthly Income',
        amount: amount,
        dayOfMonth: payday,
      );
      await repo.setIncome(newIncome);
      return newIncome;
    });
  }
}

final incomeProvider = AsyncNotifierProvider<IncomeNotifier, model.FixedExpense?>(() {
  return IncomeNotifier();
});

// 4. Fixed Expenses Notifier
class FixedExpensesNotifier extends AsyncNotifier<List<model.FixedExpense>> {
  @override
  Future<List<model.FixedExpense>> build() async {
    final repo = ref.watch(budgetRepositoryProvider);
    return repo.getFixedExpenses();
  }

  Future<void> addFixedExpense(String name, double amount, int dayOfMonth) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final repo = ref.read(budgetRepositoryProvider);
      final newExpense = model.FixedExpense(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        name: name,
        amount: amount,
        dayOfMonth: dayOfMonth,
      );
      await repo.addFixedExpense(newExpense);
      final currentList = await repo.getFixedExpenses();
      return currentList;
    });
  }

  Future<void> updateFixedExpense(String id, String name, double amount, int dayOfMonth) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final repo = ref.read(budgetRepositoryProvider);
      final updatedExpense = model.FixedExpense(
        id: id,
        name: name,
        amount: amount,
        dayOfMonth: dayOfMonth,
      );
      await repo.updateFixedExpense(updatedExpense);
      return repo.getFixedExpenses();
    });
  }

  Future<void> deleteFixedExpense(String id) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final repo = ref.read(budgetRepositoryProvider);
      await repo.deleteFixedExpense(id);
      return repo.getFixedExpenses();
    });
  }
}

final fixedExpensesProvider = AsyncNotifierProvider<FixedExpensesNotifier, List<model.FixedExpense>>(() {
  return FixedExpensesNotifier();
});

// 5. Transactions Notifier (Filtered by the currently selected month)
class TransactionsNotifier extends FamilyAsyncNotifier<List<model.Transaction>, DateTime> {
  @override
  Future<List<model.Transaction>> build(DateTime arg) async {
    final repo = ref.watch(budgetRepositoryProvider);
    return repo.getTransactions(arg.year, arg.month);
  }

  Future<void> addTransaction(double amount, DateTime date, String category, String memo) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final repo = ref.read(budgetRepositoryProvider);
      final newTx = model.Transaction(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        amount: amount,
        date: date,
        category: category,
        memo: memo,
      );
      await repo.addTransaction(newTx);
      return repo.getTransactions(arg.year, arg.month);
    });
  }

  Future<void> updateTransaction(String id, double amount, DateTime date, String category, String memo) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final repo = ref.read(budgetRepositoryProvider);
      final updatedTx = model.Transaction(
        id: id,
        amount: amount,
        date: date,
        category: category,
        memo: memo,
      );
      await repo.updateTransaction(updatedTx);
      return repo.getTransactions(arg.year, arg.month);
    });
  }

  Future<void> deleteTransaction(String id) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final repo = ref.read(budgetRepositoryProvider);
      await repo.deleteTransaction(id);
      return repo.getTransactions(arg.year, arg.month);
    });
  }
}

final transactionsProvider = AsyncNotifierProvider.family<TransactionsNotifier, List<model.Transaction>, DateTime>(() {
  return TransactionsNotifier();
});

// 6. Calculated Monthly Budget State (Computed Provider)
final monthlyBudgetsProvider = Provider<AsyncValue<List<model.DailyBudget>>>((ref) {
  final selectedMonth = ref.watch(selectedMonthProvider);
  final incomeAsync = ref.watch(incomeProvider);
  final fixedExpensesAsync = ref.watch(fixedExpensesProvider);
  final transactionsAsync = ref.watch(transactionsProvider(selectedMonth));

  // Combine async states
  if (incomeAsync.isLoading || fixedExpensesAsync.isLoading || transactionsAsync.isLoading) {
    return const AsyncValue.loading();
  }

  if (incomeAsync.hasError) return AsyncValue.error(incomeAsync.error!, incomeAsync.stackTrace!);
  if (fixedExpensesAsync.hasError) return AsyncValue.error(fixedExpensesAsync.error!, fixedExpensesAsync.stackTrace!);
  if (transactionsAsync.hasError) return AsyncValue.error(transactionsAsync.error!, transactionsAsync.stackTrace!);

  final income = incomeAsync.value;
  final fixedExpenses = fixedExpensesAsync.value ?? [];
  final transactions = transactionsAsync.value ?? [];

  if (income == null) {
    // If no income is set, we return an empty list or a state suggesting configuration is needed
    return const AsyncValue.data([]);
  }

  // Calculate budgets
  final budgets = model.BudgetCalculator.calculateMonthlyBudgets(
    year: selectedMonth.year,
    month: selectedMonth.month,
    income: income.amount,
    fixedExpenses: fixedExpenses,
    transactions: transactions,
  );

  return AsyncValue.data(budgets);
});
