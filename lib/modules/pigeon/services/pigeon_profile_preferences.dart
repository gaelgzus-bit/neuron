import 'package:shared_preferences/shared_preferences.dart';

enum PigeonFeedScope { contacts, global }

abstract final class PigeonProfilePreferences {
  static const _feedScopeKey = 'pigeon.profile.feed_scope';
  static const _showBadgesKey = 'pigeon.profile.show_badges';

  static Future<PigeonFeedScope> getFeedScope() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getString(_feedScopeKey) == 'global'
        ? PigeonFeedScope.global
        : PigeonFeedScope.contacts;
  }

  static Future<void> setFeedScope(PigeonFeedScope scope) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_feedScopeKey, scope.name);
  }

  static Future<bool> getShowBadges() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getBool(_showBadgesKey) ?? true;
  }

  static Future<void> setShowBadges(bool show) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_showBadgesKey, show);
  }
}
