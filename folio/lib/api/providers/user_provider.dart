import 'package:folio/models/settings.dart';
import 'package:folio/models/user.dart';
import 'package:folio_kreta_api/models/student.dart';
import 'package:flutter/foundation.dart';

class UserProvider with ChangeNotifier {
  final Map<String, User> _users = {};
  String? _selectedUserId;
  User? get user => _users[_selectedUserId];

  // _user properties
  String? get instituteCode => user?.instituteCode;
  String? get id => user?.id;
  String? get name => user?.name;
  String? get username => user?.username;
  String? get password => user?.password;
  Role? get role => user?.role;
  Student? get student => user?.student;
  String? get nickname => user?.nickname;
  String get picture => user?.picture ?? "";
  String? get displayName => user?.displayName;
  int? get gradeStreak => user?.gradeStreak;
  bool get isDemo => user?.isDemo ?? false;

  final SettingsProvider _settings;

  UserProvider({required SettingsProvider settings}) : _settings = settings;

  /// [save]: false selects the account without saving it as the last used
  /// one, e.g. for a background check.
  void setUser(String userId, {bool save = true}) async {
    _selectedUserId = userId;
    if (!save) return;
    await _settings.update(lastAccountId: userId);
    notifyListeners();
  }

  void addUser(User user) {
    _users[user.id] = user;
    if (kDebugMode) {
      print("DEBUG: Added User: ${user.id}");
    }
  }

  void removeUser(String userId) async {
    _users.removeWhere((key, value) => key == userId);
    if (_users.isNotEmpty) {
      setUser(_users.keys.first);
    } else {
      await _settings.update(lastAccountId: "");
    }
    notifyListeners();
  }

  User getUser(String userId) {
    return _users[userId]!;
  }

  List<User> getUsers() {
    return _users.values.toList();
  }

  void refresh() {
    notifyListeners();
  }
}
