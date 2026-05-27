import 'package:shared_preferences/shared_preferences.dart';

class LocalStorage {
  static const _joinedGroupsKey = 'joined_group_ids';

  static Future<List<String>> getJoinedGroupIds() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_joinedGroupsKey) ?? <String>[];
  }

  static Future<void> addJoinedGroupId(String groupId) async {
    final prefs = await SharedPreferences.getInstance();
    final currentIds = prefs.getStringList(_joinedGroupsKey) ?? <String>[];
    if (!currentIds.contains(groupId)) {
      currentIds.add(groupId);
      await prefs.setStringList(_joinedGroupsKey, currentIds);
    }
  }

  static Future<void> removeJoinedGroupId(String groupId) async {
    final prefs = await SharedPreferences.getInstance();
    final currentIds = prefs.getStringList(_joinedGroupsKey) ?? <String>[];
    if (currentIds.contains(groupId)) {
      currentIds.remove(groupId);
      await prefs.setStringList(_joinedGroupsKey, currentIds);
    }
  }

  static Future<void> setMyMemberId(String groupId, String memberId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('member_id_$groupId', memberId);
  }

  static Future<String?> getMyMemberId(String groupId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('member_id_$groupId');
  }

  // Global Authentication State
  static const _userIdKey = 'current_user_id';
  static const _userNameKey = 'current_user_name';

  static Future<void> setCurrentUser(String userId, String name) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_userIdKey, userId);
    await prefs.setString(_userNameKey, name);
  }

  static Future<String?> getCurrentUserId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_userIdKey);
  }

  static Future<String?> getCurrentUserName() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_userNameKey);
  }

  static Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_userIdKey);
    await prefs.remove(_userNameKey);
    await prefs.remove(_joinedGroupsKey);
    // Note: We don't clear individual member_id_$groupId because they might be useful if logged back in, 
    // or we can just ignore them.
  }
}
