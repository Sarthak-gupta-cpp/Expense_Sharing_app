import 'models.dart';

class ProposedSettlement {
  ProposedSettlement({
    required this.fromId,
    required this.fromName,
    required this.toId,
    required this.toName,
    required this.amount,
  });

  final String fromId;
  final String fromName;
  final String toId;
  final String toName;
  final double amount;
}

enum SettlementAlgorithm {
  minimizedCashFlow,
  centralMediator,
}

class SettlementCalculator {
  static List<ProposedSettlement> calculate({
    required SettlementAlgorithm algorithm,
    required List<GroupMember> members,
    required Map<String, double> netBalances,
    required List<ExpenseModel> activeExpenses,
    String? centralMediatorId,
  }) {
    // Only consider members whose balances aren't zero (ignoring rounding errors)
    final significantBalances = Map.fromEntries(
      netBalances.entries.where((e) => e.value.abs() > 0.01)
    );

    switch (algorithm) {
      case SettlementAlgorithm.minimizedCashFlow:
        return _calculateGreedy(members, significantBalances);
      case SettlementAlgorithm.centralMediator:
        return _calculateCentralMediator(members, netBalances, centralMediatorId);
    }
  }

  static List<ProposedSettlement> _calculateGreedy(
    List<GroupMember> members,
    Map<String, double> balances,
  ) {
    final debtors = <String, double>{};
    final creditors = <String, double>{};

    for (final entry in balances.entries) {
      if (entry.value < 0) debtors[entry.key] = entry.value.abs();
      if (entry.value > 0) creditors[entry.key] = entry.value;
    }

    // Sort by magnitude descending
    final sortedDebtors = debtors.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final sortedCreditors = creditors.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

    final results = <ProposedSettlement>[];
    int i = 0; // debtor index
    int j = 0; // creditor index

    while (i < sortedDebtors.length && j < sortedCreditors.length) {
      final debtor = sortedDebtors[i];
      final creditor = sortedCreditors[j];

      final amount = debtor.value < creditor.value ? debtor.value : creditor.value;

      if (amount > 0.01) {
        final debtorName = members.firstWhere((m) => m.id == debtor.key, orElse: () => _unknownMember(debtor.key)).name;
        final creditorName = members.firstWhere((m) => m.id == creditor.key, orElse: () => _unknownMember(creditor.key)).name;

        results.add(ProposedSettlement(
          fromId: debtor.key,
          fromName: debtorName,
          toId: creditor.key,
          toName: creditorName,
          amount: amount,
        ));
      }

      sortedDebtors[i] = MapEntry(debtor.key, debtor.value - amount);
      sortedCreditors[j] = MapEntry(creditor.key, creditor.value - amount);

      if (sortedDebtors[i].value <= 0.01) i++;
      if (sortedCreditors[j].value <= 0.01) j++;
    }

    return results;
  }

  static List<ProposedSettlement> _calculateCentralMediator(
    List<GroupMember> members,
    Map<String, double> balances,
    String? preferredMediatorId,
  ) {
    if (balances.isEmpty) return [];

    String mediatorId = preferredMediatorId ?? '';

    // If preferred mediator is invalid or not provided, find max positive balance
    if (!balances.containsKey(mediatorId)) {
      var maxPos = -1.0;
      for (final entry in balances.entries) {
        if (entry.value > maxPos) {
          maxPos = entry.value;
          mediatorId = entry.key;
        }
      }
    }

    // If STILL no mediator (e.g. no positive balances? Should be mathematically impossible if balances sum to 0), just pick first.
    if (mediatorId.isEmpty) {
      mediatorId = balances.keys.first;
    }

    final mediatorName = members.firstWhere((m) => m.id == mediatorId, orElse: () => _unknownMember(mediatorId)).name;
    final results = <ProposedSettlement>[];

    for (final entry in balances.entries) {
      if (entry.key == mediatorId) continue;
      
      final memberName = members.firstWhere((m) => m.id == entry.key, orElse: () => _unknownMember(entry.key)).name;

      if (entry.value < -0.01) {
        // They owe the mediator
        results.add(ProposedSettlement(
          fromId: entry.key,
          fromName: memberName,
          toId: mediatorId,
          toName: mediatorName,
          amount: entry.value.abs(),
        ));
      } else if (entry.value > 0.01) {
        // Mediator owes them
        results.add(ProposedSettlement(
          fromId: mediatorId,
          fromName: mediatorName,
          toId: entry.key,
          toName: memberName,
          amount: entry.value,
        ));
      }
    }

    return results;
  }

  static List<ProposedSettlement> _calculateDirectLedger(
    List<GroupMember> members,
    List<ExpenseModel> activeExpenses,
  ) {
    // oweMap[debtorId][creditorId] = amount
    final oweMap = <String, Map<String, double>>{};

    for (final expense in activeExpenses) {
      if (expense.isSettlement || expense.totalRatio <= 0) continue;

      final creditorId = expense.payerId;

      for (final split in expense.splits) {
        final debtorId = split.memberId;
        if (debtorId == creditorId) continue; // You don't owe yourself

        final owedAmount = expense.amount * (split.ratio / expense.totalRatio);
        if (owedAmount <= 0) continue;

        oweMap.putIfAbsent(debtorId, () => {});
        oweMap[debtorId]![creditorId] = (oweMap[debtorId]![creditorId] ?? 0) + owedAmount;
      }
    }

    // Simplify mutual debts (If A owes B 100, and B owes A 40 -> A owes B 60)
    final results = <ProposedSettlement>[];
    
    // We need to iterate over all pairs
    final processedPairs = <String>{};

    for (final debtorId in oweMap.keys) {
      for (final creditorId in oweMap[debtorId]!.keys) {
        // Unique pair key to avoid processing B->A if A->B was processed
        final pairKey = debtorId.compareTo(creditorId) < 0 
            ? '$debtorId-$creditorId' 
            : '$creditorId-$debtorId';
            
        if (processedPairs.contains(pairKey)) continue;
        processedPairs.add(pairKey);

        final aOwesB = oweMap[debtorId]?[creditorId] ?? 0;
        final bOwesA = oweMap[creditorId]?[debtorId] ?? 0;

        final net = aOwesB - bOwesA;
        if (net.abs() > 0.01) {
          String fromId, toId;
          double amount;

          if (net > 0) {
            fromId = debtorId;
            toId = creditorId;
            amount = net;
          } else {
            fromId = creditorId;
            toId = debtorId;
            amount = net.abs();
          }

          final fromName = members.firstWhere((m) => m.id == fromId, orElse: () => _unknownMember(fromId)).name;
          final toName = members.firstWhere((m) => m.id == toId, orElse: () => _unknownMember(toId)).name;

          results.add(ProposedSettlement(
            fromId: fromId,
            fromName: fromName,
            toId: toId,
            toName: toName,
            amount: amount,
          ));
        }
      }
    }

    return results;
  }

  static GroupMember _unknownMember(String id) {
    return GroupMember(
      id: id,
      groupId: '',
      userId: '',
      name: 'Unknown',
      createdAt: DateTime.now(),
    );
  }
}
