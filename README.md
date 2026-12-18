# ネオα（NEO α）

毎日の通知で「今日も己に勝ったか？」に答える個人用アプリ。初回に通知時刻を設定し、通知を展開して「はい」「いいえ」を選ぶ。通知を使わない場合はカレンダーから記録できる。

[要件定義書](docs/requirements.md) ・ [初版の進捗](https://github.com/TKWebSE/neo-arufa/issues/2)

## 構成

web/ は両OSに同梱するHTML、CSS、JavaScript。通信サーバーは不要。端末の日付をキーに、AndroidではSharedPreferences、iOSではバックアップ対象外のJSONファイルに保存する。アプリによる同期や分析送信は行わない。OSのバックアップ設定には注意する。

暫定仕様は、過去の未回答日で連続日数を区切り、今日の未回答は保留とする。達成率の分母は回答済み日数。称号の境界は30、91、121、365日。通知の重複回答は既存記録を上書きしない。訂正はホームで行う。

## Android

Windows、PowerShell 7、JDK 21、Android SDK Platform 35、Build Tools 35.0.1を使用。JAVA_HOME と ANDROID_HOME を設定し、リポジトリ直下で以下を実行する。Android 9以上で最新のSystem WebViewを使用する。

~~~powershell
pwsh -File android/build.ps1
adb install -r android/build/neo-alpha.apk
~~~

ローカルのテスト署名を使用する。鍵はandroid/buildに作られるため、同じ署名で更新する場合はそのまま保持する。AlarmManagerの省電力対応の予約を使うため、OSによる遅延があり得る。強制停止した場合はアプリを再度開く。

## iOS

macOSでXcodeとXcodeGenを用意し、リポジトリ直下で以下を実行する。iOS 16以上が対象。実機ではSigning & CapabilitiesからTeamを指定し、必要に応じてBundle Identifierを変更する。

~~~sh
xcodegen generate
open NeoAlpha.xcodeproj
~~~

毎月の日付ごとの繰り返し予約と、直近の個別メッセージ・事前回答に必要な日付指定予約を併用する。起動・回答時に変更分を更新する。個別予約は少なくとも400日分をテストする。1年以上起動も回答もしない場合、一部の日付で予約が切れることがある。日数が未確定の通知は質問だけを表示する。

## 検証

Node.js 24 と Chrome で次を実行する。画面テストは端末との接続部分をテスト用の保存処理に差し替える。

~~~sh
node --test
npm install --no-save --package-lock=false playwright-core
node tests/ui.cjs
~~~

両OSの実機で要件定義書のT01〜T09を確認する。通知許可をオンにし、数分後の時刻を設定してアプリを閉じ、通信を切って回答する。再起動後の反映、通知を閉じた場合、日付をまたいだ回答、端末ロック中の挙動も確認する。
