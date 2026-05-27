import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'models.dart';

abstract class FirestoreService {
  Stream<List<GroupModel>> watchGroups();

  Stream<List<GroupMember>> watchMembers(String groupId);

  Stream<List<ExpenseModel>> watchExpenses(String groupId);

  Future<List<GroupMember>> fetchMembers(String groupId);

  Future<GroupModel> createGroup(String name, String creatorName, String creatorUserId);

  Future<GroupModel?> getGroupByCode(String code);

  Future<GroupMember> addMember(String groupId, String name, String userId);

  Future<void> removeMember(String groupId, String memberId);

  Future<void> addExpense({
    required String groupId,
    required String title,
    required double amount,
    required String payerId,
    required String payerName,
    required String addedByUserId,
    required String addedByName,
    bool isSettlement = false,
    required List<SplitAssignment> splits,
  });

  Future<void> removeExpense({
    required String groupId,
    required String expenseId,
    required String removedByUserId,
    required String removedByName,
  });

  Future<void> addSettlement({
    required String groupId,
    required String fromId,
    required String fromName,
    required String toId,
    required String toName,
    required double amount,
    required bool isPending,
  });

  Future<void> confirmSettlement({
    required String groupId,
    required String expenseId,
  });
}

class FirebaseFirestoreService implements FirestoreService {
  FirebaseFirestoreService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  @override
  Stream<List<GroupModel>> watchGroups() {
    return _firestore
        .collection('groups')
        .snapshots()
        .map(
          (snapshot) {
            final list = snapshot.docs
                .map(GroupModel.fromDocument)
                .toList(growable: false);
            return list.toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));
          },
        )
        .handleError((_) => <GroupModel>[]);
  }

  @override
  Stream<List<GroupMember>> watchMembers(String groupId) {
    return _firestore
        .collection('groups')
        .doc(groupId)
        .collection('members')
        .orderBy('name')
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => GroupMember.fromDocument(doc, groupId))
              .toList(growable: false),
        )
        .handleError((_) => <GroupMember>[]);
  }

  @override
  Stream<List<ExpenseModel>> watchExpenses(String groupId) {
    return _firestore
        .collection('groups')
        .doc(groupId)
        .collection('expenses')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map(ExpenseModel.fromDocument)
              .toList(growable: false),
        )
        .handleError((_) => <ExpenseModel>[]);
  }

  @override
  Future<List<GroupMember>> fetchMembers(String groupId) async {
    final snapshot = await _firestore
        .collection('groups')
        .doc(groupId)
        .collection('members')
        .orderBy('name')
        .get();

    return snapshot.docs
        .map((doc) => GroupMember.fromDocument(doc, groupId))
        .toList(growable: false);
  }

  @override
  Future<GroupModel> createGroup(String name, String creatorName, String creatorUserId) async {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final rnd = Random();
    final joinCode = String.fromCharCodes(
      Iterable.generate(6, (_) => chars.codeUnitAt(rnd.nextInt(chars.length))),
    );

    final ref = _firestore.collection('groups').doc();
    
    // Fire and forget so UI doesn't hang if offline
    ref.set({
      'name': name.trim(),
      'createdAt': FieldValue.serverTimestamp(),
      'joinCode': joinCode,
      'createdBy': creatorName.trim(),
      'memberUserIds': [creatorUserId],
    });
    
    // Automatically add the creator as a member
    final member = await addMember(ref.id, creatorName, creatorUserId);
    
    // Update the group with the adminId
    ref.update({'adminId': member.id});

    return GroupModel(
      id: ref.id,
      name: name.trim(),
      createdAt: DateTime.now(),
      joinCode: joinCode,
      createdBy: creatorName.trim(),
      adminId: member.id,
      memberUserIds: [creatorUserId],
    );
  }

  @override
  Future<GroupModel?> getGroupByCode(String code) async {
    final snapshot = await _firestore
        .collection('groups')
        .where('joinCode', isEqualTo: code.trim().toUpperCase())
        .limit(1)
        .get();

    if (snapshot.docs.isEmpty) {
      return null;
    }

    return GroupModel.fromDocument(snapshot.docs.first);
  }

  @override
  Future<GroupMember> addMember(String groupId, String name, String userId) async {
    final ref = _firestore
        .collection('groups')
        .doc(groupId)
        .collection('members')
        .doc();
        
    ref.set({
      'name': name.trim(), 
      'userId': userId,
      'createdAt': FieldValue.serverTimestamp(),
    });
    
    _firestore.collection('groups').doc(groupId).update({
      'memberUserIds': FieldValue.arrayUnion([userId]),
    });
    
    return GroupMember(
      id: ref.id,
      groupId: groupId,
      userId: userId,
      name: name.trim(),
      createdAt: DateTime.now(),
    );
  }

  @override
  Future<void> removeMember(String groupId, String memberId) async {
    final doc = await _firestore
        .collection('groups')
        .doc(groupId)
        .collection('members')
        .doc(memberId)
        .get();
        
    if (doc.exists) {
      final userId = doc.data()?['userId'] as String?;
      if (userId != null && userId.isNotEmpty) {
        _firestore.collection('groups').doc(groupId).update({
          'memberUserIds': FieldValue.arrayRemove([userId]),
        });
      }
    }

    _firestore
        .collection('groups')
        .doc(groupId)
        .collection('members')
        .doc(memberId)
        .delete();
  }

  @override
  Future<void> addExpense({
    required String groupId,
    required String title,
    required double amount,
    required String payerId,
    required String payerName,
    required String addedByUserId,
    required String addedByName,
    bool isSettlement = false,
    required List<SplitAssignment> splits,
  }) async {
    final totalRatio = splits.fold<double>(
      0,
      (total, assignment) => total + assignment.ratio,
    );

    // Fire and forget
    _firestore
        .collection('groups')
        .doc(groupId)
        .collection('expenses')
        .add({
          'title': title.trim(),
          'amount': amount,
          'payerId': payerId,
          'payerName': payerName,
          'addedByUserId': addedByUserId,
          'addedByName': addedByName,
          'isSettlement': isSettlement,
          'isRemoved': false,
          'createdAt': FieldValue.serverTimestamp(),
          'totalRatio': totalRatio,
          'splits': splits
              .map(
                (assignment) => {
                  'memberId': assignment.memberId,
                  'memberName': assignment.memberName,
                  'ratio': assignment.ratio,
                },
              )
              .toList(),
        });
  }

  @override
  Future<void> addSettlement({
    required String groupId,
    required String fromId,
    required String fromName,
    required String toId,
    required String toName,
    required double amount,
    required bool isPending,
  }) async {
    _firestore
        .collection('groups')
        .doc(groupId)
        .collection('expenses')
        .add({
      'title': 'Settlement: $fromName -> $toName',
      'amount': amount,
      'payerId': fromId,
      'payerName': fromName,
      'addedByUserId': fromId, // Sender is adding this
      'addedByName': fromName,
      'isSettlement': true,
      'isPending': isPending,
      'pendingReceiverId': isPending ? toId : null,
      'isRemoved': false,
      'createdAt': FieldValue.serverTimestamp(),
      'totalRatio': 1.0,
      'splits': [
        {
          'memberId': toId,
          'memberName': toName,
          'ratio': 1.0,
        }
      ],
    });
  }

  @override
  Future<void> confirmSettlement({
    required String groupId,
    required String expenseId,
  }) async {
    await _firestore
        .collection('groups')
        .doc(groupId)
        .collection('expenses')
        .doc(expenseId)
        .update({
      'isPending': false,
      'pendingReceiverId': FieldValue.delete(),
    });
  }

  @override
  Future<void> removeExpense({
    required String groupId,
    required String expenseId,
    required String removedByUserId,
    required String removedByName,
  }) async {
    await _firestore
        .collection('groups')
        .doc(groupId)
        .collection('expenses')
        .doc(expenseId)
        .update({
      'isRemoved': true,
      'removedByUserId': removedByUserId,
      'removedByName': removedByName,
      'removedAt': FieldValue.serverTimestamp(),
    });
  }
}
