/// The signed-in user's settings row (`GET|PATCH /settings`).
class AppSettings {
  const AppSettings({
    this.profileVisibility,
    this.showAge,
    this.showCampus,
    this.showOnlineStatus,
    this.allowMessages,
    this.allowStoryReplies,
    this.notifyLikes,
    this.notifyMatches,
    this.notifyMessages,
    this.notifyCommunity,
    this.dailyLimitMinutes,
    this.quietHoursStart,
    this.quietHoursEnd,
  });

  final String? profileVisibility;
  final bool? showAge;
  final bool? showCampus;
  final bool? showOnlineStatus;
  final String? allowMessages;
  final bool? allowStoryReplies;
  final bool? notifyLikes;
  final bool? notifyMatches;
  final bool? notifyMessages;
  final bool? notifyCommunity;
  final int? dailyLimitMinutes;
  final String? quietHoursStart;
  final String? quietHoursEnd;

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    bool? asBool(dynamic value) => value is bool ? value : null;
    int? asInt(dynamic value) => value is num ? value.toInt() : null;
    String? asString(dynamic value) => value?.toString();

    return AppSettings(
      profileVisibility: asString(json['profile_visibility']),
      showAge: asBool(json['show_age']),
      showCampus: asBool(json['show_campus']),
      showOnlineStatus: asBool(json['show_online_status']),
      allowMessages: asString(json['allow_messages']),
      allowStoryReplies: asBool(json['allow_story_replies']),
      notifyLikes: asBool(json['notify_likes']),
      notifyMatches: asBool(json['notify_matches']),
      notifyMessages: asBool(json['notify_messages']),
      notifyCommunity: asBool(json['notify_community']),
      dailyLimitMinutes: asInt(json['daily_limit_minutes']),
      quietHoursStart: asString(json['quiet_hours_start']),
      quietHoursEnd: asString(json['quiet_hours_end']),
    );
  }
}
