# Firebaseバックエンド

## APNs保留中の動作

iOSプッシュは既定で無効。FCMの自動初期化もInfo.plistで停止している。
APNsの署名・キー設定が完了した将来のビルドでは
`--dart-define=IOS_PUSH_ENABLED=true` を指定して明示的に登録する。
Androidのプッシュは有効化操作で利用可能。
両OSの通知画面はFirestoreの通知履歴（最新100件）をリアルタイム表示し、
未読バッジ・個別既読・すべて既読に対応する。APNsなしでも利用できる。
履歴の生成には通知用Functionsのデプロイ完了が必要。

募集の正本はFirestore。クライアントの書き込みは東京リージョンのCallable Functionsを通す。
メンバー所属を毎回サーバーで確認し、参加・取消はFirestore Transactionで実行する。
定員0は無制限。グループは100人まで。オフライン時の参加は確定させず、オンラインで再操作する。

## ローカルテスト

Node.js 22とJavaが必要。

AndroidビルドはGradle 9.3.1 / AGP 9.1.1 / Kotlin 2.4.20を使用する。
Firebase Auth 25のKotlinメタデータに合わせ、Kotlin 2.2系から更新している。
既存Flutterプラグインとの互換性のためbuiltInKotlin/newDslのopt-outを維持し、
アプリのJVMターゲットはcompilerOptionsで17に揃える。

```sh
npm ci --prefix functions
firebase emulators:exec --project demo-himite --only firestore,auth 'cd functions && npm test'
firebase emulators:start --project demo-himite
flutter run -d chrome --dart-define=USE_FIREBASE_EMULATORS=true
```

Android Emulatorは `--dart-define=EMULATOR_HOST=10.0.2.2` を追加。
USE_FIREBASE_EMULATORSでプロジェクトIDはdemo-himiteへ切り替わる。

## 本番の前提設定

1. Blaze課金を有効化。Functions、Scheduler、Artifact Registry等に課金が発生し得る。
2. App CheckでAndroid Play Integrity、Apple App Attest/DeviceCheck、Web reCAPTCHAを登録。
   開発用debug tokenはConsoleへ登録する。本番CallableはApp Check必須。
3. Webは `--dart-define=APP_CHECK_SITE_KEY=...` を指定。サイトキーは公開値。
4. FCM Web Push証明書の公開VAPIDキーを `--dart-define=FCM_VAPID_KEY=...` で指定。
   Webのfirebase-messaging-sw.jsはHTTPSまたはlocalhostで配信する。
5. iOSのSigning & CapabilitiesでPush Notificationsを有効化し、署名プロファイルを再生成。
   APNs認証キーをFirebase Consoleへ登録する。Background ModesはInfo.plistへ設定済み。
6. CrashlyticsのシンボルアップロードをFlutterFire/Xcode/Gradleに設定し、実機でテストクラッシュを確認。
7. Google Cloudの予算アラート・Functions失敗率・通知送信失敗ログのアラートを設定。
   予算アラートは課金の上限ではない。FunctionsのmaxInstancesは10、Schedulerは1。

設定後にデプロイする。

```sh
firebase deploy --project himite-904d8 --only firestore:rules,functions
```

本リポジトリの実装作業では本番デプロイは行っていない。
新しいアプリでの募集操作には、このデプロイとApp Check設定が必要。

## 操作

設定 → アカウント → グループ・アカウント管理でグループを作成する。
招待コードを共有するとメンバーが参加できる。コード更新で古い招待を無効にできる。
主催者は名前変更、主催者交代、メンバー削除が可能。主催者は交代後に退会・アカウント削除する。
プロフィール表示名、確認メール、パスワード再設定、再認証後の削除にも対応。
削除は所属解除・参加解除・個人サブコレクション削除後にFirebase Authを削除する。
募集はグループの共有記録として残る。

Hiveの既存データは削除しない。設定から本人のFirebase UIDで作成した募集を
指定グループへコピーできる。local-userの記録は本人の特定ができないため対象外。
過去日付の募集は移行時にサーバー日時検証で拒否される。

通知は満員・内容変更・開催24時間前・締切24時間前。15分ごとのSchedulerで送信。
通知IDで重複を抑止する。FCM送信はベストエフォートで、配信保証や失敗時の再送キューは未実装。
通知履歴はusers/{uid}/notificationsに保存し、ログイン後の通知画面で表示する。
端末内データ用の旧通知画面は、Firebaseに接続しない既存テスト向けに維持する。

## 検証済みと未検証

Firestore Emulatorで部外者拒否、直接書込拒否、端末データ分離、
同時参加で最後の枠が1人に限定されること、取消の再実行、終了募集の参加拒否を確認。
本番クラウド上の権限、iOS/Android実機プッシュ、APNs、App Checkの本番認証、
Crashlyticsのシンボル化は実機・クラウド設定後に別途確認が必要。
