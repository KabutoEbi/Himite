# Firebaseバックエンド

## APNs保留中の動作

公開順はAndroid、その後iOS。正式なAndroid applicationIdとiOS Bundle IDは
`com.kabutoebi.himite`。Firebaseにも同IDで新しいアプリを登録済み。
App Checkは旧アプリの登録を引き継がないため、新アプリ側で設定・デバッグトークン登録を行う。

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

画面下部のグループアイコンから所属グループ一覧を開き、右上の＋から作成・参加する。
一覧はグループ名のみ表示し、選ぶとメンバー一覧を確認できる。
メンバー画面のメニューから招待コードの確認・コピー、主催者の管理操作、メンバーの退会ができる。
アカウント管理は設定 → アカウント管理から開く。
招待コードを共有するとメンバーが参加できる。招待コードは作成時に発行し、更新はできない。
主催者は名前変更、主催者交代、メンバー削除が可能。
プロフィール表示名、確認メール、パスワード再設定、再認証後の削除にも対応。
アカウント削除時は、他メンバーがいる主催グループの権限を参加順で次のメンバーへ引き継ぐ。
最後の1人のグループ・招待コード・そのグループの募集は削除する。
本人の募集、参加情報、通知、端末情報、ブロック情報、本人に関係する通報と投稿コピーを削除し、
Firebase Authenticationのアカウントも削除する。削除途中は書き込みと再ログインを禁止し、
途中失敗した処理は毎時のretryAccountDeletionで再開する。

## 招待制・通報・ブロック

グループの公開検索は設けず、招待コードでのみ参加する。
募集詳細の「安全とプライバシー」から通報・主催者ブロックが可能。
ブロックした主催者の募集は一覧に表示せず、互いの募集への新規参加と新しい通知を抑止する。
既存の参加取消は可能。設定の「ブロックしたユーザー」から解除できる。
通報は運営者が「設定 → アカウント管理 → 通報の確認」で確認し、
対応済みへの変更と募集削除ができる。メールへの自動送信は行わない。
サーバーはmoderatorカスタムクレームを確認し、一般ユーザーには通報一覧を公開しない。
運営者アカウントには共有デバッグアカウントを使用しない。
運営者の公開情報、問い合わせ先、費用設定は未確定。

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

## 公開前の操作改善

募集の作成・編集はサーバー成功まで入力画面を維持し、保存失敗時は再試行できる。
参加・終了・削除も成功確認後に表示を更新し、詳細画面では実行中の連打を防ぐ。
管理・移行先グループは所属一覧から選択し、主催者交代・削除対象のメンバーは表示名で選ぶ。
メンバー名は所属確認付きgetGroupMembersから取得し、メールアドレスは返さない。
新規通知にはpostIdを保存し、既読後・既読済み通知からも募集詳細へ移動できる。
削除済みや所属解除された募集は閲覧不可として案内する。
古い通知にpostIdがない場合は対象を特定できない旨を表示する。

これらのサーバー更新にはgetGroupMembers、postChanged、remindersの再デプロイが必要。
