import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../../models/customer/customer_models.dart';

/// Firebase project the SMS codes come from. The Android app id and Web API key are in Firebase console > Project settings > Your apps.
/// Phone sign-in is OFF unless the build says --dart-define=AICOS_PHONE_LOGIN=true (and has the Firebase app id and key): by default the
/// customer signs in with email or Google.
abstract final class PhoneAuthConfig {
  static const projectId = String.fromEnvironment(
    'FIREBASE_PROJECT_ID',
    defaultValue: 'aicos-e822e',
  );

  /// Switches phone (SMS code) sign-in on. Off by default: the code stays and comes back with --dart-define=AICOS_PHONE_LOGIN=true.
  static const phoneLogin = bool.fromEnvironment('AICOS_PHONE_LOGIN');
  static const apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const appId = String.fromEnvironment('FIREBASE_APP_ID');
  static const senderId = String.fromEnvironment('FIREBASE_SENDER_ID');

  /// Test numbers of the Firebase console (no real SMS) are accepted without Play Integrity / reCAPTCHA: emulator demos only.
  static const testNumbersOnly = bool.fromEnvironment('FIREBASE_TEST_PHONE');

  /// Email sign-in and sign-up for customers are switched off while phone sign-in works; the code stays and comes back with
  /// --dart-define=AICOS_EMAIL_LOGIN=true. Without phone sign-in (Demo Mode, no Firebase keys) the email form is still shown.
  static const emailLogin = bool.fromEnvironment('AICOS_EMAIL_LOGIN');

  static bool get configured =>
      phoneLogin &&
      apiKey.isNotEmpty &&
      appId.isNotEmpty &&
      projectId.isNotEmpty &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
}

/// A Vietnamese number as typed (0912 345 678, 912345678, +84 912...) in E.164 form, or null when it is not a mobile number.
String? toE164Vn(String input) {
  var digits = input.replaceAll(RegExp(r'[^0-9+]'), '');
  if (digits.startsWith('+84')) {
    digits = digits.substring(3);
  } else if (digits.startsWith('84') && digits.length == 11) {
    digits = digits.substring(2);
  } else if (digits.startsWith('0')) {
    digits = digits.substring(1);
  }
  if (!RegExp(r'^[35789][0-9]{8}$').hasMatch(digits)) return null;
  return '+84$digits';
}

/// Sends the SMS code and turns the code the customer typed into a Firebase ID token the identity service accepts.
abstract class PhoneOtpService {
  bool get available;

  /// Sends a code to [e164]. Returns the verification id to pass to [confirm], or an ID token right away when Android read the SMS by
  /// itself ([PhoneCodeSent.idToken]). Throws [CustomerApiException] with a message for the customer.
  Future<PhoneCodeSent> sendCode(String e164, {int? resendToken});

  /// Checks the 6-digit [code]; returns the ID token. Throws [CustomerApiException] when the code is wrong or expired.
  Future<String> confirm(String verificationId, String code);
}

class PhoneCodeSent {
  const PhoneCodeSent({this.verificationId, this.resendToken, this.idToken});
  final String? verificationId;
  final int? resendToken;
  final String? idToken;
}

class FirebasePhoneOtpService implements PhoneOtpService {
  FirebasePhoneOtpService._();
  static final FirebasePhoneOtpService instance = FirebasePhoneOtpService._();

  Future<FirebaseAuth>? _auth;

  @override
  bool get available => PhoneAuthConfig.configured;

  Future<FirebaseAuth> _ready() => _auth ??= () async {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: const FirebaseOptions(
          apiKey: PhoneAuthConfig.apiKey,
          appId: PhoneAuthConfig.appId,
          messagingSenderId: PhoneAuthConfig.senderId,
          projectId: PhoneAuthConfig.projectId,
        ),
      );
    }
    final auth = FirebaseAuth.instance;
    if (PhoneAuthConfig.testNumbersOnly) {
      await auth.setSettings(appVerificationDisabledForTesting: true);
    }
    await auth.setLanguageCode('vi');
    return auth;
  }();

  @override
  Future<PhoneCodeSent> sendCode(String e164, {int? resendToken}) async {
    final auth = await _ready();
    final done = Completer<PhoneCodeSent>();
    await auth.verifyPhoneNumber(
      phoneNumber: e164,
      forceResendingToken: resendToken,
      timeout: const Duration(seconds: 60),
      verificationCompleted: (credential) async {
        // Android read the SMS itself: no code to type.
        if (done.isCompleted) return;
        try {
          done.complete(
            PhoneCodeSent(idToken: await _signIn(auth, credential)),
          );
        } on CustomerApiException catch (e) {
          if (!done.isCompleted) done.completeError(e);
        }
      },
      verificationFailed: (e) {
        if (!done.isCompleted) done.completeError(_error(e));
      },
      codeSent: (verificationId, token) {
        if (!done.isCompleted) {
          done.complete(
            PhoneCodeSent(verificationId: verificationId, resendToken: token),
          );
        }
      },
      codeAutoRetrievalTimeout: (_) {},
    );
    return done.future;
  }

  @override
  Future<String> confirm(String verificationId, String code) async {
    final auth = await _ready();
    return _signIn(
      auth,
      PhoneAuthProvider.credential(
        verificationId: verificationId,
        smsCode: code.trim(),
      ),
    );
  }

  Future<String> _signIn(
    FirebaseAuth auth,
    PhoneAuthCredential credential,
  ) async {
    try {
      final result = await auth.signInWithCredential(credential);
      final token = await result.user?.getIdToken();
      // The app keeps only its own AICOS session: the Firebase one has done its job.
      await auth.signOut();
      if (token == null) throw const CustomerApiException(_generic);
      return token;
    } on FirebaseAuthException catch (e) {
      throw _error(e);
    }
  }

  static const _generic = 'Chưa xác minh được số điện thoại. Hãy thử lại.';

  static CustomerApiException _error(
    FirebaseAuthException e,
  ) => CustomerApiException(switch (e.code) {
    'invalid-phone-number' => 'Số điện thoại chưa hợp lệ.',
    'invalid-verification-code' => 'Mã OTP chưa đúng.',
    'session-expired' || 'code-expired' => 'Mã OTP đã hết hạn. Hãy gửi lại mã.',
    'too-many-requests' =>
      'Bạn đã yêu cầu quá nhiều lần. Hãy thử lại sau ít phút.',
    'quota-exceeded' => 'Hệ thống tạm hết lượt gửi SMS. Hãy thử lại sau.',
    'network-request-failed' => 'Không có kết nối mạng.',
    // Real SMS needs a billing account on the Firebase project (test numbers still work).
    _ when (e.message ?? '').contains('BILLING_NOT_ENABLED') =>
      'Hệ thống chưa gửi được SMS tới số này lúc này. Hãy thử lại sau.',
    _ => _generic,
  }, code: e.code);
}
