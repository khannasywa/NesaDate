import 'dart:math' as math;
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/services.dart';

import 'core/config/app_config.dart';
import 'core/network/api_client.dart';
import 'core/network/api_exception.dart';
import 'core/storage/token_storage.dart';
import 'models/app_notification.dart';
import 'models/app_community.dart';
import 'models/app_settings.dart';
import 'models/app_story.dart';
import 'models/app_user.dart';
import 'models/chat_models.dart';
import 'models/profile_data.dart';
import 'models/public_profile.dart';
import 'models/social_models.dart';
import 'services/auth_service.dart';
import 'services/community_service.dart';
import 'services/conversation_service.dart';
import 'services/notification_service.dart';
import 'services/profile_service.dart';
import 'services/session_controller.dart';
import 'services/settings_service.dart';
import 'services/social_service.dart';
import 'services/story_service.dart';

// Semua part harus ditulis sebelum deklarasi variabel atau class.
part 'app_avatar.dart';
part 'app_colors.dart';
part 'app_state.dart';
part 'basic_info_screen.dart';
part 'bottom_nav.dart';
part 'campus_screen.dart';
part 'chat_content.dart';
part 'chat_room_screen.dart';
part 'discover_content.dart';
part 'edit_profile_screen.dart';
part 'home_content.dart';
part 'home_screen.dart';
part 'interests_screen.dart';
part 'likes_content.dart';
part 'login_screen.dart';
part 'main_shell.dart';
part 'matched_screen.dart';
part 'n_d_button.dart';
part 'n_d_field.dart';
part 'nesa_logo.dart';
part 'nesa_date_app.dart';
part 'notification_screen.dart';
part 'onboard_scaffold.dart';
part 'org_card.dart';
part 'page_title.dart';
part 'person_card.dart';
part 'photo_profile_screen.dart';
part 'profile_content.dart';
part 'signup_screen.dart';
part 'social_profile_detail.dart';
part 'splash_screen.dart';
part 'white_panel.dart';
part 'chat_history.dart';
part 'organization_directory.dart';
part 'community_detail.dart';
part 'community_channel.dart';

// SATU SUMBER FOTO PROFIL UNTUK SELURUH APLIKASI
final ValueNotifier<String?> currentProfilePhotoPath = ValueNotifier<String?>(
  null,
);
// Sumber foto profil yang digunakan bersama oleh Profile dan Chat.
final ValueNotifier<Uint8List?> profilePhotoNotifier =
    ValueNotifier<Uint8List?>(AppState.photoBytes);

final TokenStorage tokenStorage = SecureTokenStorage();
final ApiClient apiClient = ApiClient(
  tokenStorage: tokenStorage,
  baseUrl: AppConfig.apiBaseUrl,
);
final AuthService authService = AuthService(apiClient);
final ProfileService profileService = ProfileService(apiClient);
final SocialService socialService = SocialService(apiClient);
final NotificationService notificationService = NotificationService(apiClient);
final ConversationService conversationService = ConversationService(apiClient);
final StoryService storyService = StoryService(apiClient);
final SettingsService settingsService = SettingsService(apiClient);
final CommunityService communityService = CommunityService(apiClient);
final SessionController sessionController = _createSessionController();

SessionController _createSessionController() {
  final controller = SessionController(
    authService,
    tokenStorage,
    onSessionCleared: AppState.clearLocalProfile,
    onUserLoaded: AppState.applyServerProfile,
  );
  apiClient.onUnauthorized = controller.handleUnauthorized;
  return controller;
}

void main() => runApp(const NesaDateApp());

/// Membungkus aplikasi dengan bingkai layar HP saat dibuka di browser desktop.
/// Di perangkat mobile asli, widget ini langsung meneruskan [child] tanpa bingkai.
class AppFrame extends StatelessWidget {
  final Widget child;
  const AppFrame({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    if (!kIsWeb) return child;

    final width = MediaQuery.sizeOf(context).width;
    if (width <= 600) return child;

    return ColoredBox(
      color: const Color(0xFFDDE3EA),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(28),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x33000000),
                    blurRadius: 24,
                    offset: Offset(0, 12),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(28),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

void go(BuildContext context, Widget page) =>
    Navigator.push(context, MaterialPageRoute(builder: (_) => page));

Widget _step(int n) => Padding(
  padding: const EdgeInsets.only(top: 18, bottom: 2),
  child: Row(
    children: [
      const Expanded(child: Divider(color: Color(0xFFC4C4C4), height: 1)),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 15),
        child: Text(
          '$n/4',
          style: const TextStyle(color: AppColors.ink, fontSize: 15),
        ),
      ),
      const Expanded(child: Divider(color: Color(0xFFC4C4C4), height: 1)),
    ],
  ),
);
