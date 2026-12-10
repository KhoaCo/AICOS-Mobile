import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../models/customer/customer_models.dart';

/// Google sign-in for customers. The ID token is requested for the web client of the Firebase project aicos-mobile; the identity service
/// accepts that client (Google__MobileClientId). The Android client (package name + SHA-1) lives in the same project.
abstract final class GoogleAuthConfig {
  static const serverClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
    defaultValue:
        '766009611444-4atlbmchh9jk9d4cfgvvtthfuqeitf4n.apps.googleusercontent.com',
  );

  static bool get configured =>
      serverClientId.isNotEmpty &&
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android;
}

abstract class GoogleSignInService {
  bool get available;

  /// Lets the customer pick a Google account. Returns its ID token, or null when the customer closed the picker. Throws
  /// [CustomerApiException] with a message for the customer.
  Future<String?> idToken();
}

class PluginGoogleSignInService implements GoogleSignInService {
  PluginGoogleSignInService._();
  static final PluginGoogleSignInService instance =
      PluginGoogleSignInService._();

  Future<void>? _init;

  @override
  bool get available => GoogleAuthConfig.configured;

  @override
  Future<String?> idToken() async {
    final google = GoogleSignIn.instance;
    try {
      await (_init ??= google.initialize(
        serverClientId: GoogleAuthConfig.serverClientId,
      ));
      final account = await google.authenticate();
      final token = account.authentication.idToken;
      // The account is only needed for this token: the next sign-in shows the account picker again.
      await google.signOut();
      if (token == null || token.isEmpty) {
        throw const CustomerApiException(
          'Google chưa trả về thông tin đăng nhập. Hãy thử lại.',
        );
      }
      return token;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      debugPrint('Google sign-in failed: ${e.code.name}');
      throw const CustomerApiException(
        'Chưa đăng nhập được bằng Google. Hãy thử lại.',
      );
    }
  }
}
