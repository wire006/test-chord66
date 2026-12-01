# コード耳トレ(ChordEar)

通勤中に**音声だけで**コードの響きを覚えるための iPhone アプリです。

```
[和音]─[和音]─[和音]─(考える時間)─「D minor seven」─(間)─ 次の問題 …
```

- 選んだコードからランダムに出題し、3 回鳴らした後に英語でコード名を読み上げます
- **画面ロック中も再生が続きます**。ロック画面・コントロールセンター・イヤホンから一時停止や「次へ」の操作ができます
- イヤホンが外れると自動で一時停止します(電車内で急にスピーカーから鳴らないように)
- 電話などで中断された場合は、終了後に現在の問題の最初から再開します
- マナーモード中でも鳴ります(イヤホン使用を想定)
- 和音は実際のグランドピアノを録音した音源(Salamander Grand Piano)で鳴らします

## 学習の進め方

アプリ内の「練習ステップ」で、種類の聞き分けからルート当てまで段階的に進められます。

| ステップ | 内容 | ルート | 読み上げ |
|---|---|---|---|
| 1 | メジャー / マイナー | C 固定 | 種類のみ |
| 2 | 基本の三和音(M / m / dim / aug / sus4) | C 固定 | 種類のみ |
| 3 | 基本の三和音 | 全 12 キー | 種類のみ |
| 4 | セブンス(7 / M7 / m7 / m7♭5 / dim7) | 全 12 キー | 種類のみ |
| 5 | M / m のルート当て | 全 12 キー | ルート+種類 |
| 6 | 三和音+セブンスのルート当て | 全 12 キー | ルート+種類 |

コードの種類・ルート・読み上げ方は個別に組み合わせることもできます。

### 主な設定

- **コードの種類**: 三和音 6 種、四和音 9 種、テンション 2 種(add9 / 9)
- **ルート**: 12 音から複数選択
- **読み上げ**: 「ルート+種類(D minor seven)」(既定)/「種類のみ(minor seven)」
- **鳴らし方**: 回数(既定 3 回)、パターン(和音→分散→和音 など)、転回形のランダム化、ベース音の有無、答えの後にもう一度鳴らす
- **タイミング**: 和音の長さ、和音と和音の間(0〜3 秒)、考える時間、答えの後の間
- **問題数**: 10〜100 問または無制限(1 セッションの所要時間の目安を表示)
- **音声**: 読み上げ速度、和音と声の音量

読み上げには iOS 標準の英語音声を使います。「設定 > アクセシビリティ > 読み上げコンテンツ > 声 > 英語」で高品質な音声(拡張・プレミアム)をダウンロードすると、自動的にそちらが使われます。

## iPhone へのインストール

必要なもの: **Mac**、**Xcode 16 以降**、iOS 16 以降の iPhone

1. `ChordEar.xcodeproj` を Xcode で開く
2. ターゲット「ChordEar」>「Signing & Capabilities」で **Team** に自分の Apple ID を選ぶ
   (Bundle Identifier が重複してエラーになる場合は `com.example.ChordEar` を自分用の名前に変える)
3. iPhone を Mac に接続し、実行先に iPhone を選んで ▶(Run)
4. 初回は iPhone 側で「設定 > 一般 > VPN とデバイス管理」から開発者を信頼する。iOS 16 以降では「設定 > プライバシーとセキュリティ > デベロッパモード」をオンにする必要もある

> 無料の Apple ID で入れたアプリは **7 日で起動できなくなります**。その場合は再度 Xcode から Run してください。
> 有料の Apple Developer Program(年額)に登録すると 1 年間有効になり、TestFlight でも配布できます。

### ダブルクリックで更新・再インストール(`tools/ChordEar-Update.command`)

最新版のダウンロード → ビルド → iPhone へのインストール → 起動 までを自動で行うスクリプトです。
7 日ごとの署名切れの貼り直しにも使えます。

**初回の準備**

1. Xcode を起動し、「Settings > Accounts」に Apple ID を追加する
2. iPhone 側でデベロッパモードをオンにし、Mac とケーブルでつないで「このコンピュータを信頼」する
3. ターミナルでリポジトリを取得し、スクリプトをデスクトップにコピーする
   ```sh
   git clone https://github.com/wire006/test-chord66.git ~/test-chord66
   cp ~/test-chord66/tools/ChordEar-Update.command ~/Desktop/
   ```
   git で取得したファイルには「ダウンロード品」の印が付かないため、macOS の警告が出ずに
   そのままダブルクリックで実行できます(実行権限も付いた状態でコピーされます)。
   スクリプトを更新したときも、同じ `cp` コマンドでデスクトップのファイルを差し替えてください。
4. 必要に応じて、スクリプト冒頭の「設定」を編集する
   - `PROJECT_DIR`: ダウンロード先(既定は `~/test-chord66`。無ければ自動で clone)
   - `BRANCH`: 取得するブランチ(既定は `main`)
   - `TEAM_ID` / `BUNDLE_ID`: 空欄なら自動検出

**「Apple は … マルウェアが含まれていないことを検証できませんでした」と表示される場合**

ブラウザなどでダウンロードしたスクリプトには「ダウンロード品」の印(quarantine 属性)が付くため、
macOS の Gatekeeper に止められます。次のどちらかで実行できるようになります。

- ターミナルで印を外し、実行権限を付ける(おすすめ)
  ```sh
  xattr -d com.apple.quarantine ~/Desktop/ChordEar-Update.command
  chmod +x ~/Desktop/ChordEar-Update.command
  ```
- 一度ダブルクリックして警告を閉じたあと、「システム設定 > プライバシーとセキュリティ」の下の方にある
  「“ChordEar-Update.command”は開いていません」の横の **「このまま開く」** を押す
  (macOS 15 Sequoia 以降は、右クリック >「開く」では許可できなくなりました)

**動作**

- 手元の変更(Xcode で Team を設定した場合など)は自動で `git stash` に退避してから最新版を取得します
- Team ID と Bundle ID は、プロジェクトファイルを書き換えずにビルド時の引数として渡します
  (自動検出の順: スクリプトの設定 → 手元のプロジェクト設定 → 前回使った値 → キーチェーンの開発証明書)
- `Bundle ID が使用できない` というエラーが出たら、`BUNDLE_ID` を `com.自分の名前.ChordEar` などに変更してください
- リポジトリが非公開の場合は、事前に Mac の git で GitHub にログインしておく必要があります

## 仕組み

```
ChordEar/
├── ChordEarApp.swift
├── Model/
│   ├── ChordTheory.swift        ルート・コードの種類・読み上げテキスト・ボイシング
│   ├── TrainingSettings.swift   設定項目と練習ステップ(プリセット)
│   ├── QuestionGenerator.swift  ランダム出題(種類を均等に選び、同じコードの連続を避ける)
│   └── SettingsStore.swift      設定の保存(UserDefaults)
├── Audio/
│   ├── ChordSynth.swift         和音の生成(ピアノ音源。読み込めない場合は倍音合成で代用)
│   ├── PianoSampleBank.swift    ピアノ音源の読み込みと音程合わせ
│   ├── SpeechRenderer.swift     AVSpeechSynthesizer の音声を PCM として取り出す
│   ├── QuestionRenderer.swift   1 問分の音声(和音×3+考える時間 / 読み上げ+間)を生成
│   └── TrainingEngine.swift     先読み再生・ロック画面操作・中断処理
├── Views/                       SwiftUI の画面
└── Resources/Piano/             ピアノ音源(WAV 15 ファイル / 約 4.6 MB)
Config/Info.plist                バックグラウンド再生(UIBackgroundModes = audio)
tools/ChordEar-Update.command    最新版の取得・ビルド・インストールを一括で行うスクリプト
```

画面ロック中も確実に鳴らすため、読み上げを `speak()` で直接再生するのではなく、`AVSpeechSynthesizer.write` で
**音声データとして取り出し、和音と一緒に 1 本の AVAudioEngine のタイムラインに並べて**再生しています。
次の 1 問を常に先読みしてキューに積むため、問題の間で途切れることもありません。

### ピアノ音源

[Salamander Grand Piano](https://github.com/Tonejs/audio/tree/master/salamander)(Yamaha C5)のうち、
C2〜F♯5 の短 3 度ごとの 15 音を使っています。モノラル化・冒頭の無音除去・3.6 秒への切り詰めを行っています。
間の音は、最も近いサンプルの再生速度を変えて(最大 ±1 半音)作っています。

## クレジット

- ピアノ音源: **Salamander Grand Piano** © Alexander Holm — [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/)
  (Tone.js 配布版を加工して使用)

## 今後の拡張案

- 苦手なコードを多めに出題する
- コード進行(II–V–I など)の聞き取りモード
- 自分の声で録音したコード名を使う
