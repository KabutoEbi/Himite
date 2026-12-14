import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

/// Owns device registration for a single authenticated session.
class NotificationService {
  final FirebaseMessaging messaging;
  final FirebaseFirestore firestore;
  StreamSubscription<String>? _registration;
  StreamSubscription<RemoteMessage>? _messages;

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
    _registration = messaging.onRegistered.listen((token) async {
      try {
        await firestore.doc('users/$uid/devices/$token').set({'token': token});
      } catch (error) {
        onError(error);
      }
    }, onError: onError);
    _messages = FirebaseMessaging.onMessage.listen((message) {
      onMessage(message.notification?.title ?? '新しいお知らせがあります');
    }, onError: onError);
  }

  Future<void> enable() async {
    final permission = await messaging.requestPermission();
    if (permission.authorizationStatus != AuthorizationStatus.authorized &&
        permission.authorizationStatus != AuthorizationStatus.provisional) {
      throw StateError('端末の設定で通知を許可してください');
    }
    const vapid = String.fromEnvironment('FCM_VAPID_KEY');
    await messaging.register(vapidKey: vapid.isEmpty ? null : vapid);
  }

  Future<void> unregister() => messaging.unregister();

  Future<void> dispose() async {
    await _registration?.cancel();
    await _messages?.cancel();
  }
}
