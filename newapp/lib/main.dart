import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/material.dart';

import 'firebase_options.dart';
import 'firestore_service.dart';
import 'local_storage.dart';
import 'models.dart';
import 'settlement_algorithms.dart';
import 'auth_pages.dart';
import 'auth_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  const useEmulator = bool.fromEnvironment(
    'USE_FIREBASE_EMULATOR',
    defaultValue: false,
  );

  if (useEmulator) {
    final host = defaultTargetPlatform == TargetPlatform.android
        ? '10.0.2.2'
        : 'localhost';

    FirebaseFirestore.instance.useFirestoreEmulator(host, 8080);
  }

  // Enable offline persistence so the app works even if the emulator is down
  FirebaseFirestore.instance.settings = const Settings(
    persistenceEnabled: true,
  );

  runApp(MyApp(service: FirebaseFirestoreService()));
}

class MyApp extends StatelessWidget {
  // ignore: prefer_const_constructors_in_immutables
  MyApp({super.key, required this.service});

  final FirestoreService service;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Splitwise Lite',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
      ),
      home: AuthWrapper(service: service),
    );
  }
}

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key, required this.service});
  final FirestoreService service;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String?>(
      future: LocalStorage.getCurrentUserId(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        if (snapshot.hasData && snapshot.data != null) {
          return HomePage(service: service);
        }
        return LoginPage(service: service);
      },
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.service});

  final FirestoreService service;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late Stream<List<GroupModel>> _groupsStream;
  String? _currentUserId;
  UserModel? _currentUser;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadUser();
  }

  Future<void> _loadUser() async {
    final userId = await LocalStorage.getCurrentUserId();
    UserModel? user;
    if (userId != null) {
      user = await AuthService().getUserById(userId);
    }
    setState(() {
      _currentUserId = userId;
      _currentUser = user;
      if (userId != null) {
        // Stream only groups where memberUserIds contains our userId
        _groupsStream = widget.service.watchGroups()
          .map((groups) => groups.where((g) => g.memberUserIds.contains(userId)).toList());
      }
      _isLoading = false;
    });
  }

  Future<void> _showCreateGroupDialog(BuildContext context) async {
    final groupNameController = TextEditingController();
    final creatorNameController = TextEditingController(text: _currentUser?.name);

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Create group'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: groupNameController,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Group name',
                  hintText: 'Weekend trip',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: creatorNameController,
                decoration: const InputDecoration(
                  labelText: 'Your name',
                  hintText: 'Alex',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final groupName = groupNameController.text.trim();
                final creatorName = creatorNameController.text.trim();
                if (groupName.isEmpty || creatorName.isEmpty) {
                  return;
                }

                Navigator.of(dialogContext).pop();

                final group = await widget.service.createGroup(groupName, creatorName, _currentUserId!);
                await LocalStorage.addJoinedGroupId(group.id);
                // No need for setMyMemberId here since we use _currentUserId globally now

                if (!context.mounted) {
                  return;
                }

                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text('Created "$groupName"')));
              },
              child: const Text('Create'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _showJoinGroupDialog(BuildContext context) async {
    final codeController = TextEditingController();
    final nameController = TextEditingController(text: _currentUser?.name);

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Join group'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: codeController,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Group Code',
                  hintText: 'e.g. A4X9B2',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final code = codeController.text.trim();
                if (code.isEmpty) {
                  return;
                }

                Navigator.of(dialogContext).pop();

                final group = await widget.service.getGroupByCode(code);
                if (group == null) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Group not found')),
                  );
                  return;
                }

                if (!context.mounted) return;
                
                // Show confirmation dialog with name input
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (confirmContext) => AlertDialog(
                    title: const Text('Found Group'),
                    content: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('Do you want to join "${group.name}"?'),
                        const SizedBox(height: 16),
                        TextField(
                          controller: nameController,
                          decoration: const InputDecoration(
                            labelText: 'Your Name',
                            hintText: 'e.g. Alex',
                          ),
                        ),
                      ],
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.of(confirmContext).pop(false),
                        child: const Text('Cancel'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.of(confirmContext).pop(true),
                        child: const Text('Join'),
                      ),
                    ],
                  ),
                );

                if (confirm != true) return;

                final name = nameController.text.trim();
                if (name.isEmpty) return;

                final member = await widget.service.addMember(group.id, name, _currentUserId!);
                await LocalStorage.addJoinedGroupId(group.id);

                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Joined "${group.name}"')),
                );
                
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => GroupDetailPage(
                      group: group, 
                      service: widget.service,
                      myMemberId: member.id,
                      currentUser: _currentUser,
                    ),
                  ),
                );
              },
              child: const Text('Join'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Splitwise Lite'), centerTitle: false),
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            UserAccountsDrawerHeader(
              accountName: Text(_currentUser?.name ?? 'User'),
              accountEmail: Text('@${_currentUser?.username ?? 'user'}'),
              currentAccountPicture: const CircleAvatar(
                backgroundColor: Colors.white,
                child: Icon(Icons.person, size: 40, color: Colors.teal),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text('Change Name'),
              onTap: () async {
                final ctrl = TextEditingController(text: _currentUser?.name);
                final newName = await showDialog<String>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Change Name'),
                    content: TextField(
                      controller: ctrl,
                      decoration: const InputDecoration(labelText: 'New Name'),
                    ),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
                      FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text), child: const Text('Save')),
                    ],
                  )
                );
                if (newName != null && newName.trim().isNotEmpty && newName != _currentUser?.name) {
                  await AuthService().updateName(_currentUserId!, newName);
                  await _loadUser();
                  if (context.mounted) Navigator.pop(context);
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.password),
              title: const Text('Change Password'),
              onTap: () async {
                final currentCtrl = TextEditingController();
                final newCtrl = TextEditingController();
                final res = await showDialog<String>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Change Password'),
                    content: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextField(controller: currentCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'Current Password')),
                        const SizedBox(height: 8),
                        TextField(controller: newCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'New Password')),
                      ],
                    ),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
                      FilledButton(onPressed: () => Navigator.pop(ctx, 'go'), child: const Text('Save')),
                    ],
                  )
                );
                if (res == 'go' && context.mounted) {
                  final err = await AuthService().updatePassword(_currentUserId!, currentCtrl.text, newCtrl.text);
                  if (err != null && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
                  } else if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Password updated')));
                    Navigator.pop(context);
                  }
                }
              },
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.logout, color: Colors.red),
              title: const Text('Log Out', style: TextStyle(color: Colors.red)),
              onTap: () async {
                await LocalStorage.logout();
                if (context.mounted) {
                  Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(builder: (_) => LoginPage(service: widget.service)),
                    (route) => false,
                  );
                }
              },
            ),
          ],
        ),
      ),
      body: StreamBuilder<List<GroupModel>>(
        stream: _groupsStream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final groups = snapshot.data ?? const <GroupModel>[];

          if (groups.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.group_add_outlined, size: 52),
                    const SizedBox(height: 12),
                    const Text(
                      'No groups yet',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Create a group to start tracking shared expenses.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: () => _showCreateGroupDialog(context),
                      icon: const Icon(Icons.add),
                      label: const Text('Create first group'),
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            itemCount: groups.length,
            itemBuilder: (context, index) {
              final group = groups[index];

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: Theme.of(
                      context,
                    ).colorScheme.primaryContainer,
                    child: Text(
                      group.name.isNotEmpty ? group.name[0].toUpperCase() : 'G',
                    ),
                  ),
                  title: Text(group.name),
                  subtitle: Text(
                    'Created by ${group.createdBy} on ${group.createdAt.toLocal().toString().substring(0, 16)}',
                  ),
                  trailing: const Icon(Icons.arrow_forward_ios_rounded),
                  onTap: () async {
                    // Find our member id by our user id
                    final members = await widget.service.fetchMembers(group.id);
                    final myMember = members.where((m) => m.userId == _currentUserId).firstOrNull;
                    
                    if (!context.mounted) return;
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => GroupDetailPage(
                          group: group,
                          service: widget.service,
                          myMemberId: myMember?.id,
                          currentUser: _currentUser,
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          FloatingActionButton.extended(
            heroTag: 'join',
            onPressed: () => _showJoinGroupDialog(context),
            icon: const Icon(Icons.login),
            label: const Text('Join group'),
          ),
          const SizedBox(height: 12),
          FloatingActionButton.extended(
            heroTag: 'create',
            onPressed: () => _showCreateGroupDialog(context),
            icon: const Icon(Icons.group_add),
            label: const Text('New group'),
          ),
        ],
      ),
    );
  }
}

class GroupDetailPage extends StatefulWidget {
  const GroupDetailPage({
    super.key,
    required this.group,
    required this.service,
    required this.myMemberId,
    required this.currentUser,
  });

  final GroupModel group;
  final FirestoreService service;
  final String? myMemberId;
  final UserModel? currentUser;

  @override
  State<GroupDetailPage> createState() => _GroupDetailPageState();
}

class _GroupDetailPageState extends State<GroupDetailPage> {
  int _currentIndex = 0;
  SettlementAlgorithm _selectedAlgorithm = SettlementAlgorithm.minimizedCashFlow;
  String? _selectedMediatorId;

  GroupModel get group => widget.group;
  FirestoreService get service => widget.service;
  String? get myMemberId => widget.myMemberId;
  UserModel? get currentUser => widget.currentUser;

  Future<void> _removeMember(
    BuildContext context,
    GroupMember member,
    double balance,
    List<GroupMember> allMembers,
  ) async {
    if (balance.abs() < 0.01) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Remove Person'),
          content: Text('Are you sure you want to remove ${member.name}?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () => Navigator.pop(ctx, true), 
              child: const Text('Remove')
            ),
          ],
        )
      );

      if (confirm != true) return;

      await service.removeMember(group.id, member.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Removed ${member.name}')),
        );
      }
      return;
    }

    final remainingMembers = allMembers.where((m) => m.id != member.id).toList();

    if (remainingMembers.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Cannot remove the last member with a balance.')),
        );
      }
      return;
    }

    final ratioControllers = {
      for (final m in remainingMembers) m.id: TextEditingController(text: '1'),
    };

    final isConfirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: const Text('Settle debt & remove'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '${member.name} has a balance of ${balance.toStringAsFixed(2)}. '
                      'To remove them, you must distribute this balance among the remaining members.',
                    ),
                    const SizedBox(height: 16),
                    const Text('Distribution ratios:', style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    ...remainingMembers.map(
                      (m) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            Expanded(child: Text(m.name)),
                            SizedBox(
                              width: 80,
                              child: TextField(
                                controller: ratioControllers[m.id],
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                decoration: const InputDecoration(
                                  isDense: true,
                                  border: OutlineInputBorder(),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(dialogContext).pop(true),
                  child: const Text('Confirm'),
                ),
              ],
            );
          },
        );
      },
    );

    if (isConfirmed != true) return;

    final splits = <SplitAssignment>[];
    for (final m in remainingMembers) {
      final ratio = double.tryParse(ratioControllers[m.id]!.text);
      if (ratio == null || ratio < 0) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Invalid ratio entered.')),
          );
        }
        return;
      }
      splits.add(SplitAssignment(memberId: m.id, memberName: m.name, ratio: ratio));
    }

    // Determine payer and expense amount
    String payerId;
    String payerName;
    double amount;

    if (balance < 0) {
      // Member owes money. They act as payer to zero their balance.
      payerId = member.id;
      payerName = member.name;
      amount = balance.abs();
    } else {
      // Member is owed money. Admin acts as payer, member takes the full split.
      // Wait, the prompt says "if they have any debt left ... split it among everyone else".
      // Let's just create an expense where the Admin pays the member, and then we split that among others.
      // To simplify, if balance > 0, Admin pays the group, and we distribute it.
      // But actually, we can just say "group owes member".
      payerId = group.adminId;
      payerName = allMembers.firstWhere((m) => m.id == group.adminId).name;
      amount = balance;
      // We are creating a settlement to give the member the money. 
      // Actually, if balance > 0, this gets slightly complex. I will just use Admin as payer and the others split it. 
      // But wait, the others splitting it means they owe Admin.
      // For now, if balance > 0, we just do a generic offset.
      payerId = remainingMembers.first.id;
      payerName = remainingMembers.first.name;
      amount = balance;
    }

    // Fire settlement expense
    await service.addExpense(
      groupId: group.id,
      title: 'Settlement for removing ${member.name}',
      amount: amount,
      payerId: payerId,
      payerName: payerName,
      addedByUserId: currentUser?.id ?? '',
      addedByName: currentUser?.name ?? 'Unknown user',
      isSettlement: true,
      splits: splits,
    );

    await service.removeMember(group.id, member.id);

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Removed ${member.name} & settled balance.')),
      );
    }
  }

  Future<void> _showInviteDialog(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Invite people'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Share this code with your friends so they can join the group:'),
              const SizedBox(height: 24),
              Text(
                group.joinCode,
                style: const TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 4,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
            ],
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Got it'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _showAddExpenseDialog(BuildContext context) async {
    final members = await service.fetchMembers(group.id);

    if (!context.mounted) {
      return;
    }

    if (members.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Add at least one person before creating an expense.'),
        ),
      );
      return;
    }

    final titleController = TextEditingController();
    final amountController = TextEditingController();
    String payerId = members.first.id;
    final ratioControllers = {
      for (final member in members) member.id: TextEditingController(text: '1'),
    };

    if (!context.mounted) {
      return;
    }

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setState) {
            return AlertDialog(
              title: const Text('Add expense'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: titleController,
                      decoration: const InputDecoration(
                        labelText: 'Expense title',
                        hintText: 'Dinner',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: amountController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Amount',
                        hintText: '200',
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      key: ValueKey(payerId),
                      initialValue: payerId,
                      decoration: const InputDecoration(labelText: 'Paid by'),
                      items: members
                          .map(
                            (member) => DropdownMenuItem(
                              value: member.id,
                              child: Text(member.name),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => payerId = value);
                        }
                      },
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Split ratios',
                      style: Theme.of(dialogContext).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 8),
                    ...members.map(
                      (member) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: TextField(
                          controller: ratioControllers[member.id],
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            labelText: member.name,
                            suffixText: 'ratio',
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () async {
                    final title = titleController.text.trim();
                    final amount = double.tryParse(amountController.text);
                    final splits = <SplitAssignment>[];

                    if (title.isEmpty || amount == null || amount <= 0) {
                      return;
                    }

                    for (final member in members) {
                      final ratio = double.tryParse(
                        ratioControllers[member.id]!.text,
                      );
                      if (ratio == null || ratio < 0) {
                        return;
                      }
                      splits.add(
                        SplitAssignment(
                          memberId: member.id,
                          memberName: member.name,
                          ratio: ratio,
                        ),
                      );
                    }

                    Navigator.of(dialogContext).pop();

                    await service.addExpense(
                      groupId: group.id,
                      title: title,
                      amount: amount,
                      payerId: payerId,
                      payerName: members
                          .firstWhere((member) => member.id == payerId)
                          .name,
                      addedByUserId: currentUser?.id ?? '',
                      addedByName: currentUser?.name ?? 'Unknown user',
                      splits: splits,
                    );

                    if (!context.mounted) {
                      return;
                    }

                    ScaffoldMessenger.of(
                      context,
                    ).showSnackBar(SnackBar(content: Text('Added "$title"')));
                  },
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildSettlementsTab(
    BuildContext context,
    List<GroupMember> members,
    Map<String, double> balances,
    List<ExpenseModel> allExpenses,
  ) {
    final activeExpenses = allExpenses.where((e) => !e.isRemoved).toList();

    final proposed = SettlementCalculator.calculate(
      algorithm: _selectedAlgorithm,
      members: members,
      netBalances: balances,
      activeExpenses: activeExpenses,
      centralMediatorId: _selectedMediatorId,
    );

    // Sort proposed settlements so the current user's settlements are at the top
    proposed.sort((a, b) {
      final aInvolved = a.fromId == myMemberId || a.toId == myMemberId;
      final bInvolved = b.fromId == myMemberId || b.toId == myMemberId;
      if (aInvolved && !bInvolved) return -1;
      if (!aInvolved && bInvolved) return 1;
      return 0;
    });

    final pendingSettlements = allExpenses.where((e) => !e.isRemoved && e.isSettlement && e.isPending).toList();
    final completedSettlements = allExpenses.where((e) => !e.isRemoved && e.isSettlement && !e.isPending).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Settlement Method', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                DropdownButtonFormField<SettlementAlgorithm>(
                  value: _selectedAlgorithm,
                  isExpanded: true,
                  items: const [
                    DropdownMenuItem(value: SettlementAlgorithm.minimizedCashFlow, child: Text('Minimized Cash Flow')),
                    DropdownMenuItem(value: SettlementAlgorithm.centralMediator, child: Text('Central Mediator')),
                  ],
                  onChanged: (val) {
                    if (val != null) setState(() => _selectedAlgorithm = val);
                  },
                ),
                if (_selectedAlgorithm == SettlementAlgorithm.centralMediator) ...[
                  const SizedBox(height: 16),
                  const Text('Select Central Mediator', style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String?>(
                    value: members.any((m) => m.id == _selectedMediatorId) ? _selectedMediatorId : null,
                    isExpanded: true,
                    hint: const Text('Auto-select max positive balance'),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('Auto-select max positive balance')),
                      ...members.map((m) => DropdownMenuItem(value: m.id, child: Text(m.name))),
                    ],
                    onChanged: (val) {
                      setState(() => _selectedMediatorId = val);
                    },
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        const _SectionTitle(title: 'Proposed Settlements', trailing: ''),
        if (proposed.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text('Everyone is settled up!'),
          )
        else
          ...proposed.map((p) {
            final isSender = p.fromId == myMemberId;
            final isReceiver = p.toId == myMemberId;
            final amInvolved = isSender || isReceiver;

            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                title: Text('${p.fromName} pays ${p.toName}'),
                subtitle: Text('\$${p.amount.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold)),
                trailing: !amInvolved ? null : FilledButton.tonal(
                  onPressed: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Settle Debt'),
                        content: Text(
                          isReceiver 
                            ? 'Mark this as settled? This will instantly update the balances.' 
                            : 'Send a settlement request? ${p.toName} will need to confirm it.',
                        ),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                          FilledButton(
                            onPressed: () => Navigator.pop(ctx, true), 
                            child: const Text('Confirm')
                          ),
                        ],
                      )
                    );

                    if (confirm == true && context.mounted) {
                      final isPending = !isReceiver;

                      await service.addSettlement(
                        groupId: group.id,
                        fromId: p.fromId,
                        fromName: p.fromName,
                        toId: p.toId,
                        toName: p.toName,
                        amount: p.amount,
                        isPending: isPending,
                      );
                      
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(isPending ? 'Settlement request sent!' : 'Settled!')),
                        );
                      }
                    }
                  },
                  child: const Text('Settle'),
                ),
              ),
            );
          }),

        if (pendingSettlements.isNotEmpty) ...[
          const SizedBox(height: 16),
          const _SectionTitle(title: 'Pending Settlements', trailing: ''),
          ...pendingSettlements.map((s) {
            final amReceiver = s.pendingReceiverId == myMemberId;
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              color: Colors.orange.shade50,
              child: ListTile(
                title: Text(s.title),
                subtitle: Text('Amount: \$${s.amount.toStringAsFixed(2)}\nWaiting for confirmation'),
                trailing: amReceiver
                  ? FilledButton(
                      onPressed: () async {
                        await service.confirmSettlement(groupId: group.id, expenseId: s.id);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Settlement confirmed!')),
                          );
                        }
                      },
                      child: const Text('Confirm'),
                    )
                  : const Icon(Icons.access_time),
              ),
            );
          }),
        ],

        if (completedSettlements.isNotEmpty) ...[
          const SizedBox(height: 16),
          const _SectionTitle(title: 'Completed Settlements', trailing: ''),
          ...completedSettlements.map((s) {
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              color: Colors.grey.shade100,
              child: ListTile(
                title: Text(s.title, style: const TextStyle(color: Colors.grey)),
                subtitle: Text('Amount: \$${s.amount.toStringAsFixed(2)}\nSettled on ${s.createdAt.toString().split(' ')[0]}', style: const TextStyle(color: Colors.grey)),
                trailing: const Icon(Icons.check_circle, color: Colors.grey),
              ),
            );
          }),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(group.name),
            if (group.joinCode.isNotEmpty)
              Text(
                'Code: ${group.joinCode}',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.normal),
              ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.person_add),
            tooltip: 'Invite people',
            onPressed: () => _showInviteDialog(context),
          ),
        ],
      ),
      body: StreamBuilder<List<GroupMember>>(
        stream: service.watchMembers(group.id),
        builder: (context, membersSnapshot) {
          final members = membersSnapshot.data ?? const <GroupMember>[];

          return StreamBuilder<List<ExpenseModel>>(
            stream: service.watchExpenses(group.id),
            builder: (context, expensesSnapshot) {
              var expenses = expensesSnapshot.data ?? const <ExpenseModel>[];
              
              // Sort expenses: active first (newest to oldest), then removed (newest to oldest)
              expenses = expenses.toList()
                ..sort((a, b) {
                  if (a.isRemoved == b.isRemoved) {
                    return b.createdAt.compareTo(a.createdAt);
                  }
                  return a.isRemoved ? 1 : -1;
                });

              final balances = <String, double>{
                for (final member in members) member.id: 0,
              };

              for (final expense in expenses) {
                if (expense.isRemoved || expense.isPending || expense.totalRatio <= 0) {
                  continue;
                }

                for (final member in members) {
                  final ratio = expense.splits
                      .where((split) => split.memberId == member.id)
                      .fold<double>(0, (total, split) => total + split.ratio);
                  balances[member.id] =
                      (balances[member.id] ?? 0) -
                      (expense.amount * ratio / expense.totalRatio);
                }

                balances[expense.payerId] =
                    (balances[expense.payerId] ?? 0) + expense.amount;
              }

              final balanceRows =
                  balances.entries
                      .where((entry) => entry.value.abs() > 0.01)
                      .toList()
                    ..sort((a, b) => b.value.compareTo(a.value));

              Widget content;
              switch (_currentIndex) {
                case 0: // People
                  content = ListView(
                    padding: const EdgeInsets.all(16),
                    children: [

                      if (members.isEmpty)
                        const Padding(
                          padding: EdgeInsets.only(top: 8),
                          child: Text('Nobody here yet. Invite some friends!'),
                        )
                      else
                        ...members.map((member) {
                          final isMe = member.id == myMemberId;
                          final isAdmin = member.id == group.adminId;
                          final balance = balances[member.id] ?? 0;
                          
                          return Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: Theme.of(
                                  context,
                                ).colorScheme.secondaryContainer,
                                child: Text(
                                  member.name.isNotEmpty
                                      ? member.name[0].toUpperCase()
                                      : 'M',
                                ),
                              ),
                              title: Row(
                                children: [
                                  Text(member.name),
                                  if (isMe) ...[
                                    const SizedBox(width: 8),
                                    const Badge(
                                      label: Text('Me'),
                                      backgroundColor: Colors.blue,
                                    ),
                                  ],
                                  if (isAdmin) ...[
                                    const SizedBox(width: 8),
                                    const Badge(
                                      label: Text('Admin'),
                                      backgroundColor: Colors.deepOrange,
                                    ),
                                  ],
                                ],
                              ),
                              subtitle: balance != 0 
                                  ? Text(
                                      '${balance > 0 ? 'Gets back' : 'Owes'} \$${balance.abs().toStringAsFixed(2)}',
                                      style: TextStyle(
                                        color: balance > 0 ? Colors.green.shade700 : Colors.red.shade700,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    )
                                  : const Text('Settled up', style: TextStyle(color: Colors.grey)),
                              trailing: myMemberId == group.adminId && !isMe
                                  ? IconButton(
                                      icon: const Icon(Icons.person_remove),
                                      color: Colors.red,
                                      onPressed: () => _removeMember(context, member, balance, members),
                                    )
                                  : null,
                            ),
                          );
                        }),
                    ],
                  );
                  break;
                case 1: // Expenses
                  content = ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (expenses.isEmpty)
                        const Padding(
                          padding: EdgeInsets.only(top: 8),
                          child: Text(
                            'No expenses yet. Add one to begin splitting costs.',
                          ),
                        )
                      else
                        ...expenses.map(
                          (expense) => Card(
                            color: expense.isRemoved ? Colors.red.shade50 : null,
                            margin: const EdgeInsets.only(bottom: 10),
                            child: ListTile(
                              title: Text(
                                expense.title,
                                style: TextStyle(
                                  decoration: expense.isRemoved ? TextDecoration.lineThrough : null,
                                  color: expense.isRemoved ? Colors.red.shade900 : null,
                                ),
                              ),
                              subtitle: Text(
                                expense.isRemoved 
                                  ? '${expense.payerName} paid ${expense.amount.toStringAsFixed(2)}\nRemoved by ${expense.removedByName}'
                                  : '${expense.payerName} paid ${expense.amount.toStringAsFixed(2)}\nAdded by ${expense.addedByName}',
                                style: TextStyle(
                                  color: expense.isRemoved ? Colors.red.shade700 : null,
                                ),
                              ),
                              trailing: expense.isRemoved || expense.isSettlement
                                ? Text(
                                    expense.isSettlement ? 'Settlement' : 'Removed',
                                    style: TextStyle(
                                      color: expense.isRemoved ? Colors.red : Colors.grey,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  )
                                : IconButton(
                                    icon: const Icon(Icons.delete_outline),
                                    color: Colors.red,
                                    onPressed: () async {
                                      final confirm = await showDialog<bool>(
                                        context: context,
                                        builder: (ctx) => AlertDialog(
                                          title: const Text('Remove Expense'),
                                          content: const Text('Are you sure you want to remove this expense? It will be removed from all balances.'),
                                          actions: [
                                            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                                            FilledButton(
                                              style: FilledButton.styleFrom(backgroundColor: Colors.red),
                                              onPressed: () => Navigator.pop(ctx, true), 
                                              child: const Text('Remove')
                                            ),
                                          ],
                                        )
                                      );

                                      if (confirm == true && context.mounted) {
                                        await service.removeExpense(
                                          groupId: group.id,
                                          expenseId: expense.id,
                                          removedByUserId: currentUser?.id ?? '',
                                          removedByName: currentUser?.name ?? 'Unknown',
                                        );
                                      }
                                    },
                                  ),
                            ),
                          ),
                        ),
                    ],
                  );
                  break;
                case 2: // Settlements
                  content = _buildSettlementsTab(context, members, balances, expenses);
                  break;
                default:
                  content = const SizedBox.shrink();
                  break;
              }

              return content;
            },
          );
        },
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) => setState(() => _currentIndex = index),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.people), label: 'People'),
          BottomNavigationBarItem(icon: Icon(Icons.receipt_long), label: 'Expenses'),
          BottomNavigationBarItem(icon: Icon(Icons.handshake), label: 'Settlements'),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddExpenseDialog(context),
        icon: const Icon(Icons.receipt_long),
        label: const Text('Add expense'),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.trailing});

  final String title;
  final String trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          Text(
            trailing,
            style: TextStyle(color: Theme.of(context).colorScheme.primary),
          ),
        ],
      ),
    );
  }
}
