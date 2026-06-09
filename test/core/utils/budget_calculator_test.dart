import 'package:flutter_test/flutter_test.dart';
import 'package:flex_budget/core/utils/budget_calculator.dart';

void main() {
  group('BudgetCalculator Tests', () {
    test('Calculates equal daily budget when no variable spending occurs', () {
      final year = 2026;
      final month = 6; // June has 30 days
      final income = 3000000.0; // 3,000,000 KRW
      final fixedExpenses = [
        const FixedExpense(id: '1', name: 'Rent', amount: 300000.0, dayOfMonth: 10),
        const FixedExpense(id: '2', name: 'Sub', amount: 50000.0, dayOfMonth: 25),
      ];

      // Net variable budget = (3,000,000 * 0.5) - 350,000 = 1,150,000
      // Daily budget should be 1,150,000 / 30 = 38,333.333...

      final dailyBudgets = BudgetCalculator.calculateMonthlyBudgets(
        year: year,
        month: month,
        income: income,
        fixedExpenses: fixedExpenses,
        transactions: [],
      );

      expect(dailyBudgets.length, 30);
      for (int i = 0; i < 30; i++) {
        final budget = dailyBudgets[i];
        final expectedBudget = 1150000.0 / (30 - i);
        expect(budget.dailyAvailableBudget, closeTo(expectedBudget, 0.01));
        expect(budget.actualVariableSpend, 0.0);
        expect(budget.netBalance, closeTo(expectedBudget, 0.01));
      }

      // Check scheduled fixed expenses match correct days
      expect(dailyBudgets[9].fixedExpenses.length, 1);
      expect(dailyBudgets[9].fixedExpenses.first.name, 'Rent');
      expect(dailyBudgets[24].fixedExpenses.length, 1);
      expect(dailyBudgets[24].fixedExpenses.first.name, 'Sub');
    });

    test('Redistributes budget correctly when spending matches daily budget', () {
      final year = 2026;
      final month = 6;
      final income = 3000000.0;
      final fixedExpenses = [
        const FixedExpense(id: '1', name: 'Rent', amount: 300000.0, dayOfMonth: 10),
      ];
      // Net variable budget = 1,500,000 - 300,000 = 1,200,000
      // Day 1 base budget = 1,200,000 / 30 = 40,000

      // Suppose user spends exactly 40,000 on Day 1
      final transactions = [
        Transaction(id: 't1', amount: 40000.0, date: DateTime(year, month, 1), category: 'Food', memo: ''),
      ];

      final dailyBudgets = BudgetCalculator.calculateMonthlyBudgets(
        year: year,
        month: month,
        income: income,
        fixedExpenses: fixedExpenses,
        transactions: transactions,
      );

      // Day 1: base 40,000, spend 40,000
      expect(dailyBudgets[0].dailyAvailableBudget, 40000.0);
      expect(dailyBudgets[0].actualVariableSpend, 40000.0);
      expect(dailyBudgets[0].netBalance, 0.0);

      // Day 2: remaining budget 1,160,000. Remaining days: 29.
      // Base budget = 1,160,000 / 29 = 40,000.
      expect(dailyBudgets[1].dailyAvailableBudget, 40000.0);
    });

    test('Redistributes budget (increase/decrease) on overspend or underspend', () {
      final year = 2026;
      final month = 6;
      final income = 3000000.0;
      final fixedExpenses = <FixedExpense>[]; // Net budget = 1,500,000. Base budget = 50,000

      final transactions = [
        // Day 1: Under-spend (spend only 20,000 instead of 50,000)
        Transaction(id: 't1', amount: 20000.0, date: DateTime(year, month, 1), category: 'Food', memo: ''),
        // Day 2: Over-spend (spend 140,000 instead of ~51,000)
        Transaction(id: 't2', amount: 140000.0, date: DateTime(year, month, 2), category: 'Shopping', memo: ''),
      ];

      final dailyBudgets = BudgetCalculator.calculateMonthlyBudgets(
        year: year,
        month: month,
        income: income,
        fixedExpenses: fixedExpenses,
        transactions: transactions,
      );

      // Day 1:
      // Base: 50,000
      // Spend: 20,000
      // Net balance: 30,000
      expect(dailyBudgets[0].dailyAvailableBudget, 50000.0);
      expect(dailyBudgets[0].actualVariableSpend, 20000.0);
      expect(dailyBudgets[0].netBalance, 30000.0);

      // Day 2:
      // Remaining: 1,500,000 - 20,000 = 1,480,000
      // Remaining days: 29
      // Base budget: 1,480,000 / 29 = 51,034.48
      expect(dailyBudgets[1].dailyAvailableBudget, closeTo(51034.48, 0.01));
      expect(dailyBudgets[1].actualVariableSpend, 140000.0);

      // Day 3:
      // Remaining: 1,480,000 - 140,000 = 1,340,000
      // Remaining days: 28
      // Base budget: 1,340,000 / 28 = 47,857.14 (Decreased because of Day 2 overspend)
      expect(dailyBudgets[2].dailyAvailableBudget, closeTo(47857.14, 0.01));
    });
  });
}
