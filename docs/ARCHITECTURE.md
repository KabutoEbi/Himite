# コード構成

## Flutter

- main.dart: 起動とMaterialApp。Hiveは既存記録の移行用に初期化する。
- theme/app_theme.dart: アプリ共通の色・入力欄・ボタンのテーマ。
- screens/auth_gate.dart: Firebase認証ストリームに応じた画面切り替え。
- screens/session_home.dart: ログイン中の募集購読と操作。セッション終了時に購読を解除。
- repositories/cloud_repository.dart: Firestoreのグループ別募集購読とCallable API。
  Firestore/Functionsはコンストラクタから差し替え可能。
- repositories/account_repository.dart: Firebase Authのプロフィール・確認・再認証・削除。
- services/notification_service.dart: セッションのFCM登録更新、受信、許可要求。
- models/post_notification.dart: 時刻を引数に取る通知判定。FirebaseとUIから独立。
- widgets/post_card.dart: ホームの募集カード。
- widgets/post_list.dart: 自分の予定の一覧表示。
- screens/cloud_settings_screen.dart: 設定の表示・ダイアログと操作ごとのメソッド。

生成ファイルfirebase_options.dartとネイティブプロジェクト設定は生成形式を維持する。
小さなモデル・日時整形などは既存APIを維持し、不必要な分割を避ける。

## Cloud Functions

- index.js: デプロイする関数のエクスポートだけを集約する。
- src/shared.js: Admin初期化、Firestore、認証・入力・グループ所属検証。
- src/groups.js: グループ作成、参加、退会、主催者操作。
- src/posts.js: 募集CRUD、参加・取消Transaction。
- src/accounts.js: 再認証時刻確認とアカウント削除。
- src/notifications.js: 募集・グループトリガー、通知履歴、FCM、リマインダー。

関数名・リージョン・Firestoreパスはリファクタリング前と同じ。
Prettierを使い、npm run format:check / npm run checkで確認する。

## 検証

```sh
flutter analyze
flutter test
flutter build web --release --no-wasm-dry-run
npm --prefix functions run check
npm --prefix functions run format:check
firebase emulators:exec --project demo-himite --only firestore,auth 'cd functions && npm test'
```

本番設定・通知配信の制約はBACKEND.mdを参照。
