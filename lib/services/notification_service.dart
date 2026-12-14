import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

/// Owns device registration for a single authenticated session.
class NotificationService {
  static bool get pushSupported =>
      kIsWeb ||
      defaultTargetPlatform != TargetPlatform.iOS ||
      const bool.fromEnvironment('IOS_PUSH_ENABLED');
  final FirebaseMessaging messaging;
  final FirebaseFirestore firestore;
  StreamSubscription<String>? _registration;
  StreamSubscription<RemoteMessage>? _messages;
  Completer<void>? _pendingRegistration;
  bool _disposed = false;

  NotificationService({
    FirebaseMessaging? messaging,
    FirebaseFirestore? firestore,
  }) : messaging = messaging ?? FirebaseMessaging.instance,
       firestore = firestore ?? FirebaseFirestore.instance;

  void listen(
    String uid, {
    required void Function(String) onMessage,
    required void Function(Object) onError,
  }) {
    if (!pushSupported) return;
    _registration = messaging.onRegistered.listen((token) async {
      try {
        await firestore.doc('users/$uid/devices/$token').set({'token': token});
        if (_pendingRegistration?.isCompleted == false) {
          _pendingRegistration!.complete();
        }
      } catch (error) {
        if (_pendingRegistration?.isCompleted == false) {
          _pendingRegistration!.completeError(error);
        }
        onError(error);
      }
    }, onError: onError);
    _messages = FirebaseMessaging.onMessage.listen((message) {
      onMessage(message.notification?.title ?? '新しいお知らせがあります');
    }, onError: onError);
  }

  Future<void> enable() async {
    if (!pushSupported) {
      throw StateError('iOSのプッシュ通知は準備中です。アプリ内の通知をご利用ください');
    }
    if (_disposed || _registration == null) {
      throw StateError('ログイン後に通知を有効にしてください');
    }
    if (_pendingRegistration != null) {
      throw StateError('通知を登録中です。しばらくお待ちください');
    }
    final permission = await messaging.requestPermission();
    if (permission.authorizationStatus != AuthorizationStatus.authorized &&
        permission.authorizationStatus != AuthorizationStatus.provisional) {
      throw StateError('端末の設定で通知を許可してください');
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      String? apnsToken;
      for (var attempt = 0; attempt < 10; attempt++) {
        if (_disposed) throw StateError('ログインし直してください');
        apnsToken = await messaging.getAPNSToken();
        if (apnsToken != null) break;
        await Future<void>.delayed(const Duration(milliseconds: 500));
      }
      if (apnsToken == null) {
        throw StateError(
          'APNsに登録できません。iOSの署名・Push Notifications設定を確認し、再試行してください',
        );
      }
    }
    const vapid = String.fromEnvironment('FCM_VAPID_KEY');
    final pending = Completer<void>();
    _pendingRegistration = pending;
    // Attach the error handler before register() can emit an event.
    final saved = pending.future.timeout(const Duration(seconds: 20));
    try {
      await Future.wait([
        messaging.register(vapidKey: vapid.isEmpty ? null : vapid),
        saved,
      ]);
    } finally {
      _pendingRegistration = null;
    }
  }

  Future<void> unregister() async {
    if (pushSupported) await messaging.unregister();
  }

  Future<void> dispose() async {
    _disposed = true;
    if (_pendingRegistration?.isCompleted == false) {
      _pendingRegistration!.completeError(StateError('通知登録が中断されました'));
    }
    await _registration?.cancel();
    await _messages?.cancel();
  }
}
