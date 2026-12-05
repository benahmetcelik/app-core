import 'package:shared_preferences/shared_preferences.dart';

/// Thin wrapper over SharedPreferences so apps and services share one store.
class Storage {
  Storage(this.prefs);
  final SharedPreferences prefs;

  static Future<Storage> open() async => Storage(await SharedPreferences.getInstance());

  String? getString(String k) => prefs.getString(k);
  int getInt(String k, [int d = 0]) => prefs.getInt(k) ?? d;
  bool getBool(String k, [bool d = false]) => prefs.getBool(k) ?? d;
  List<String> getList(String k) => prefs.getStringList(k) ?? const [];
  Future<void> setString(String k, String v) => prefs.setString(k, v);
  Future<void> setInt(String k, int v) => prefs.setInt(k, v);
  Future<void> setBool(String k, bool v) => prefs.setBool(k, v);
  Future<void> setList(String k, List<String> v) => prefs.setStringList(k, v);
  Future<void> remove(String k) => prefs.remove(k);
}
