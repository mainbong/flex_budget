import '../../core/utils/budget_calculator.dart' as model;

abstract class BudgetRepository {
  Future<model.FixedExpense?> getIncome();
  Future<void> setIncome(model.FixedExpense income);

  Future<List<model.FixedExpense>> getFixedExpenses();
  Future<void> addFixedExpense(model.FixedExpense expense);
  Future<void> updateFixedExpense(model.FixedExpense expense);
  Future<void> deleteFixedExpense(String id);

  Future<List<model.Transaction>> getTransactions(int year, int month);
  Future<void> addTransaction(model.Transaction tx);
  Future<void> updateTransaction(model.Transaction tx);
  Future<void> deleteTransaction(String id);
}
