import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'models.dart';
import 'local_storage.dart';

class AuthService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  String _hashPassword(String password) {
    final bytes = utf8.encode(password);
    final digest = sha256.convert(bytes);
    return digest.toString();
  }

  Future<UserModel?> login(String username, String password) async {
    final hashed = _hashPassword(password);
    
    final snapshot = await _firestore
        .collection('users')
        .where('username', isEqualTo: username.toLowerCase().trim())
        .where('passwordHash', isEqualTo: hashed)
        .limit(1)
        .get();

    if (snapshot.docs.isEmpty) {
      return null;
    }

    final user = UserModel.fromDocument(snapshot.docs.first);
    await LocalStorage.setCurrentUser(user.id, user.name);
    return user;
  }

  Future<String?> createAccount(String name, String username, String password) async {
    final safeUsername = username.toLowerCase().trim();
    
    // Check uniqueness
    final snapshot = await _firestore
        .collection('users')
        .where('username', isEqualTo: safeUsername)
        .limit(1)
        .get();

    if (snapshot.docs.isNotEmpty) {
      return 'Username already exists';
    }

    final hashed = _hashPassword(password);
    final ref = _firestore.collection('users').doc();
    
    final user = UserModel(
      id: ref.id,
      username: safeUsername,
      name: name.trim(),
      passwordHash: hashed,
    );

    await ref.set(user.toMap());
    await LocalStorage.setCurrentUser(user.id, user.name);
    
    return null; // Null means success
  }

  Future<void> updateName(String userId, String newName) async {
    await _firestore.collection('users').doc(userId).update({'name': newName.trim()});
    await LocalStorage.setCurrentUser(userId, newName.trim());
  }

  Future<String?> updatePassword(String userId, String currentPassword, String newPassword) async {
    final doc = await _firestore.collection('users').doc(userId).get();
    if (!doc.exists) return 'User not found';
    
    final user = UserModel.fromDocument(doc);
    final hashedCurrent = _hashPassword(currentPassword);
    
    if (user.passwordHash != hashedCurrent) {
      return 'Incorrect current password';
    }
    
    final hashedNew = _hashPassword(newPassword);
    await _firestore.collection('users').doc(userId).update({'passwordHash': hashedNew});
    return null;
  }

  Future<UserModel?> getUserById(String userId) async {
    final doc = await _firestore.collection('users').doc(userId).get();
    if (!doc.exists) return null;
    return UserModel.fromDocument(doc);
  }
}
