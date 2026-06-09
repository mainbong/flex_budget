import 'package:flutter/foundation.dart';

@immutable
class FixedExpense {
  final String id;
  final String name;
  final double amount;
  final int dayOfMonth;

  const FixedExpense({
    required this.id,
    required this.name,
    required this.amount,
    required this.dayOfMonth,
  });
}

@immutable
class Transaction {
  final String id;
  final double amount;
  final DateTime date;
  final String category;
  final String memo;

  const Transaction({
    required this.id,
    required this.amount,
    required this.date,
    required this.category,
    required this.memo,
  });
}

@immutable
class DailyBudget {
  final int day;
  final DateTime date;
  final double dailyAvailableBudget; // Today's spendable limit before any spend
  final double actualVariableSpend;   // Sum of variable transactions today
  final List<FixedExpense> fixedExpenses; // Fixed expenses scheduled today
  final double netBalance;            // dailyAvailableBudget - actualVariableSpend

  const DailyBudget({
    required this.day,
    required this.date,
    required this.dailyAvailableBudget,
    required this.actualVariableSpend,
    required this.fixedExpenses,
    required this.netBalance,
  });
}

class BudgetCalculator {
  /// Calculates the daily budgets for the entire month.
  ///
  /// [year] and [month] specify the target calendar month.
  /// [income] is the total monthly income.
  /// [fixedExpenses] are the scheduled fixed expenses.
  /// [transactions] are the actual variable spend transactions for this month.
  static List<DailyBudget> calculateMonthlyBudgets({
    required int year,
    required int month,
    required double income,
    required List<FixedExpense> fixedExpenses,
    required List<Transaction> transactions,
  }) {
    // Safe lookup for days in month
    final daysInMonth = month == 2
        ? (((year % 4 == 0 && year % 100 != 0) || (year % 400 == 0)) ? 29 : 28)
        : const [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31][month - 1];
    final List<DailyBudget> dailyBudgets = [];

    // Calculate total fixed expenses for the month
    final totalFixedExpenses = fixedExpenses.fold<double>(
      0.0,
      (sum, item) => sum + item.amount,
    );

    // Core Formula (Option A): Net Variable Budget = (Income * 0.5) - Fixed Expenses
    final double netVariableBudget = (income * 0.5) - totalFixedExpenses;
    double remainingVariableBudget = netVariableBudget;

    // Group variable transactions by day of the month
    final Map<int, double> dailyVariableSpendMap = {};
    for (var tx in transactions) {
      if (tx.date.year == year && tx.date.month == month) {
        final day = tx.date.day;
        dailyVariableSpendMap[day] = (dailyVariableSpendMap[day] ?? 0.0) + tx.amount;
      }
    }

    // Group fixed expenses by day of the month
    final Map<int, List<FixedExpense>> dailyFixedExpensesMap = {};
    for (var fe in fixedExpenses) {
      dailyFixedExpensesMap[fe.dayOfMonth] = dailyFixedExpensesMap[fe.dayOfMonth] ?? [];
      dailyFixedExpensesMap[fe.dayOfMonth]!.add(fe);
    }

    // Chronologically simulate each day to distribute budget
    for (int day = 1; day <= daysInMonth; day++) {
      final date = DateTime(year, month, day);
      final daysRemaining = daysInMonth - day + 1;

      // Calculate today's budget before spending (Option A for redistribution: remaining budget / remaining days)
      final todayBudget = remainingVariableBudget / daysRemaining;

      final actualVariableSpend = dailyVariableSpendMap[day] ?? 0.0;
      final todayFixedExpenses = dailyFixedExpensesMap[day] ?? [];

      dailyBudgets.add(
        DailyBudget(
          day: day,
          date: date,
          dailyAvailableBudget: todayBudget,
          actualVariableSpend: actualVariableSpend,
          fixedExpenses: todayFixedExpenses,
          netBalance: todayBudget - actualVariableSpend,
        ),
      );

      // Subtract today's variable spend to get remaining budget for the next day
      remainingVariableBudget -= actualVariableSpend;
    }

    return dailyBudgets;
  }
}
