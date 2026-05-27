import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:newapp/firestore_service.dart';
import 'package:newapp/main.dart';
import 'package:newapp/models.dart';

class _TestFirestoreService implements FirestoreService {
  @override
  Stream<List<GroupModel>> watchGroups() => Stream.value(const <GroupModel>[]);

  @override
  Stream<List<GroupMember>> watchMembers(String groupId) =>
      Stream.value(const <GroupMember>[]);

  @override
  Stream<List<ExpenseModel>> watchExpenses(String groupId) =>
      Stream.value(const <ExpenseModel>[]);

  @override
  Future<List<GroupMember>> fetchMembers(String groupId) async =>
      const <GroupMember>[];

  @override
  Future<GroupModel> createGroup(String name) async =>
      GroupModel(id: 'test-group', name: name, createdAt: DateTime.now());

  @override
  Future<void> addMember(String groupId, String name) async {}

  @override
  Future<void> addExpense({
    required String groupId,
    required String title,
    required double amount,
    required String payerId,
    required String payerName,
    required List<SplitAssignment> splits,
  }) async {}
}

void main() {
  testWidgets('Splitwise app renders the home screen', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(MyApp(service: _TestFirestoreService()));
    await tester.pumpAndSettle();

    expect(find.text('Splitwise Lite'), findsOneWidget);
    expect(find.text('No groups yet'), findsOneWidget);
    expect(find.byIcon(Icons.group_add), findsOneWidget);
  });
}
