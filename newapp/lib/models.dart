import 'package:cloud_firestore/cloud_firestore.dart';

class UserModel {
  UserModel({
    required this.id,
    required this.username,
    required this.name,
    required this.passwordHash,
  });

  final String id;
  final String username;
  final String name;
  final String passwordHash;

  factory UserModel.fromDocument(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? <String, dynamic>{};
    return UserModel(
      id: doc.id,
      username: (data['username'] as String?) ?? '',
      name: (data['name'] as String?) ?? '',
      passwordHash: (data['passwordHash'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'username': username,
      'name': name,
      'passwordHash': passwordHash,
    };
  }
}

class GroupModel {
  GroupModel({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.joinCode,
    required this.createdBy,
    required this.adminId,
    required this.memberUserIds,
  });

  final String id;
  final String name;
  final DateTime createdAt;
  final String joinCode;
  final String createdBy;
  final String adminId;
  final List<String> memberUserIds;

  factory GroupModel.fromDocument(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? <String, dynamic>{};
    final timestamp = data['createdAt'] as Timestamp?;

    return GroupModel(
      id: doc.id,
      name: (data['name'] as String?) ?? 'Untitled group',
      createdAt: timestamp?.toDate() ?? DateTime.now(),
      joinCode: (data['joinCode'] as String?) ?? '',
      createdBy: (data['createdBy'] as String?) ?? 'Unknown',
      adminId: (data['adminId'] as String?) ?? '',
      memberUserIds: List<String>.from(data['memberUserIds'] as List<dynamic>? ?? []),
    );
  }
}

class GroupMember {
  GroupMember({
    required this.id,
    required this.groupId,
    required this.userId,
    required this.name,
    required this.createdAt,
  });

  final String id;
  final String groupId;
  final String userId;
  final String name;
  final DateTime createdAt;

  factory GroupMember.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> doc,
    String groupId,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    final timestamp = data['createdAt'] as Timestamp?;

    return GroupMember(
      id: doc.id,
      groupId: groupId,
      userId: (data['userId'] as String?) ?? '',
      name: (data['name'] as String?) ?? 'Unknown member',
      createdAt: timestamp?.toDate() ?? DateTime.now(),
    );
  }
}

class SplitAssignment {
  SplitAssignment({
    required this.memberId,
    required this.memberName,
    required this.ratio,
  });

  final String memberId;
  final String memberName;
  final double ratio;
}

class ExpenseModel {
  ExpenseModel({
    required this.id,
    required this.title,
    required this.amount,
    required this.payerId,
    required this.payerName,
    required this.addedByUserId,
    required this.addedByName,
    this.isRemoved = false,
    this.removedByUserId,
    this.removedByName,
    this.removedAt,
    this.isSettlement = false,
    this.isPending = false,
    this.pendingReceiverId,
    required this.createdAt,
    required this.splits,
    required this.totalRatio,
  });

  final String id;
  final String title;
  final double amount;
  final String payerId;
  final String payerName;
  final String addedByUserId;
  final String addedByName;
  final bool isRemoved;
  final String? removedByUserId;
  final String? removedByName;
  final DateTime? removedAt;
  final bool isSettlement;
  final bool isPending;
  final String? pendingReceiverId;
  final DateTime createdAt;
  final List<SplitAssignment> splits;
  final double totalRatio;

  factory ExpenseModel.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    final timestamp = data['createdAt'] as Timestamp?;
    final rawSplits = data['splits'] as List<dynamic>? ?? const <dynamic>[];

    return ExpenseModel(
      id: doc.id,
      title: (data['title'] as String?) ?? 'Unnamed expense',
      amount: (data['amount'] as num?)?.toDouble() ?? 0,
      payerId: (data['payerId'] as String?) ?? '',
      payerName: (data['payerName'] as String?) ?? 'Unknown payer',
      addedByUserId: (data['addedByUserId'] as String?) ?? '',
      addedByName: (data['addedByName'] as String?) ?? 'Unknown user',
      isRemoved: (data['isRemoved'] as bool?) ?? false,
      removedByUserId: data['removedByUserId'] as String?,
      removedByName: data['removedByName'] as String?,
      removedAt: (data['removedAt'] as Timestamp?)?.toDate(),
      isSettlement: (data['isSettlement'] as bool?) ?? false,
      isPending: (data['isPending'] as bool?) ?? false,
      pendingReceiverId: data['pendingReceiverId'] as String?,
      createdAt: timestamp?.toDate() ?? DateTime.now(),
      splits: rawSplits
          .map(
            (item) => SplitAssignment(
              memberId: (item['memberId'] as String?) ?? '',
              memberName: (item['memberName'] as String?) ?? 'Unknown member',
              ratio: (item['ratio'] as num?)?.toDouble() ?? 0,
            ),
          )
          .toList(),
      totalRatio: (data['totalRatio'] as num?)?.toDouble() ?? 0,
    );
  }
}
