import 'package:apexo/services/archived.dart';
import 'package:apexo/services/launch.dart';
import 'package:apexo/utils/demo_generator.dart';
import 'package:apexo/utils/constants.dart';
import 'package:apexo/core/offline_store.dart';

import 'expense_model.dart';

class Expenses extends OfflineStore<Expense> {
  Expenses()
      : super(
          modeling: Expense.fromJson,
          tableName: expensesTable,
          isDemo: launch.isDemo,
          showArchived: showArchived,
        );

  @override
  init() {
    super.init();
    
    // Load demo data if in demo mode
    if (launch.isDemo && docs.isEmpty) {
      setAll(demoExpenses(100));
    }
  }

  List<String> get allIssuers {
    Set<String> issuers = {};
    for (var doc in docs.values) {
      issuers.add(doc.issuer);
    }
    return issuers.toList();
  }

  List<String> get allTags {
    Set<String> tags = {};
    for (var doc in docs.values) {
      for (var tag in doc.tags) {
        tags.add(tag);
      }
    }
    return tags.toList();
  }

  List<String> get allItems {
    Set<String> items = {};
    for (var doc in docs.values) {
      for (var item in doc.items) {
        items.add(item);
      }
    }
    return items.toList();
  }

  List<String> get allPhones {
    Set<String> phones = {};
    for (var doc in docs.values) {
      phones.add(doc.phoneNumber);
    }
    return phones.toList();
  }

  String? getPhoneNumber(String issuer) {
    for (var doc in docs.values) {
      if (doc.issuer == issuer) {
        return doc.phoneNumber;
      }
    }
    return null;
  }
  
  /// Get expenses by date range
  List<Expense> getByDateRange(DateTime start, DateTime end) {
    return present.values.where((expense) {
      return expense.date.isAfter(start.subtract(Duration(days: 1))) &&
             expense.date.isBefore(end.add(Duration(days: 1)));
    }).toList();
  }
  
  /// Get expenses by tag
  List<Expense> getByTag(String tag) {
    return present.values.where((expense) {
      return expense.tags.contains(tag);
    }).toList();
  }
  
  /// Get expenses by item
  List<Expense> getByItem(String item) {
    return present.values.where((expense) {
      return expense.items.contains(item);
    }).toList();
  }
  
  /// Get expenses by issuer
  List<Expense> getByIssuer(String issuer) {
    return present.values.where((expense) {
      return expense.issuer.toLowerCase().contains(issuer.toLowerCase());
    }).toList();
  }
  
  /// Get total expenses amount for a date range
  double getTotalForDateRange(DateTime start, DateTime end) {
    final expenses = getByDateRange(start, end);
    return expenses.fold(0, (total, expense) => total + expense.amount);
  }
  
  /// Get total expenses amount by tag
  double getTotalByTag(String tag) {
    final expenses = getByTag(tag);
    return expenses.fold(0, (total, expense) => total + expense.amount);
  }
  
  /// Get expenses by amount range
  List<Expense> getByAmountRange(double min, double max) {
    return present.values.where((expense) {
      return expense.amount >= min && expense.amount <= max;
    }).toList();
  }
}

final expenses = Expenses();
