import '../../core/utils/budget_calculator.dart' as model;
import '../../domain/repositories/budget_repository.dart';
import '../local/database_helper.dart';

class BudgetRepositoryImpl implements BudgetRepository {
  final DatabaseHelper _dbHelper = DatabaseHelper.instance;

  @override
  Future<model.FixedExpense?> getIncome() {
    return _dbHelper.getIncome();
  }

  @override
  Future<void> setIncome(model.FixedExpense income) async {
    await _dbHelper.setIncome(income);
  }

  @override
  Future<List<model.FixedExpense>> getFixedExpenses() {
    return _dbHelper.getFixedExpenses();
  }

  @override
  Future<void> addFixedExpense(model.FixedExpense expense) async {
    await _dbHelper.insertFixedExpense(expense);
  }

  @override
  Future<void> updateFixedExpense(model.FixedExpense expense) async {
    await _dbHelper.updateFixedExpense(expense);
  }

  @override
  Future<void> deleteFixedExpense(String id) async {
    await _dbHelper.deleteFixedExpense(id);
  }

  @override
  Future<List<model.Transaction>> getTransactions(int year, int month) {
    return _dbHelper.getTransactionsForMonth(year, month);
  }

  @override
  Future<void> addTransaction(model.Transaction tx) async {
    await _dbHelper.insertTransaction(tx);
  }

  @override
  Future<void> updateTransaction(model.Transaction tx) async {
    await _dbHelper.updateTransaction(tx);
  }

  @override
  Future<void> deleteTransaction(String id) async {
    await _dbHelper.deleteTransaction(id);
  }
}
