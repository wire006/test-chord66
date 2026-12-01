#!/bin/bash
#
# ChordEar(コード耳トレ)最新版ダウンロード&再ビルド&実機インストール用スクリプト
# ------------------------------------------------------------
# デスクトップに置いてダブルクリックすると、
#   1) GitHub から最新のプログラムをダウンロード(初回は clone、以降は pull)
#   2) ビルド(署名の自動更新つき)
#   3) 接続中の iPhone へインストールして起動
# までを自動で行います。
# (無料アカウントで約 7 日ごとに切れる署名の貼り直しにも使えます)
#
# 使い方:
#   1) 下の「設定」を自分の環境に合わせて編集
#   2) このファイルをデスクトップにコピーしてダブルクリック
#      git で取得したリポジトリからコピーすると、macOS の警告は出ません:
#        cp ~/test-chord66/tools/ChordEar-Update.command ~/Desktop/
#      ブラウザでダウンロードして「検証できませんでした」と出た場合は、ターミナルで:
#        xattr -d com.apple.quarantine ~/Desktop/ChordEar-Update.command
#        chmod +x ~/Desktop/ChordEar-Update.command
#
# 前提: Xcode 15 以降(xcrun devicectl を使用)、git
#       Xcode > Settings > Accounts に Apple ID を追加済みであること
# ------------------------------------------------------------
set -o pipefail

# ===== 設定(必要に応じて書き換え)=========================
REPO_URL="${REPO_URL:-https://github.com/wire006/test-chord66.git}"
BRANCH="${BRANCH:-main}"                                        # 取得するブランチ
PROJECT_DIR="${PROJECT_DIR:-$HOME/test-chord66}"               # ダウンロード先(無ければ自動で作成)
SCHEME="ChordEar"
CONFIGURATION="${CONFIGURATION:-Debug}"
# 空欄なら自動検出(ローカルのプロジェクト設定 → 前回の値 → キーチェーンの開発証明書 の順)。例: ABCDE12345
TEAM_ID="${TEAM_ID:-}"
# 空欄なら自動検出(ローカルのプロジェクト設定 → com.example.ChordEar)。
# 無料アカウントでは他の人と重複できないので、エラーになったら com.自分の名前.ChordEar などにする
BUNDLE_ID="${BUNDLE_ID:-}"
# ===========================================================

PBXPROJ_REL="ChordEar.xcodeproj/project.pbxproj"
SIGNING_CACHE=".chordear-signing"   # 前回使った Team ID / Bundle ID(git 管理外)
DEFAULT_BUNDLE_ID="com.example.ChordEar"

pause_exit() { echo; read -n1 -r -p "Enterキーで閉じる..."; echo; exit "${1:-0}"; }

# pbxproj から最初に見つかった設定値を取り出す(例: DEVELOPMENT_TEAM)
read_build_setting() {
  [ -f "$2" ] || return 0
  grep -Eo "$1 = \"?[^\";]+\"?;" "$2" | head -1 | sed -E "s/^$1 = \"?([^\";]+)\"?;$/\1/"
}

echo "▶ ChordEar 最新版の取得とビルドを開始します"
command -v git >/dev/null || { echo "✖ git が見つかりません(xcode-select --install を実行してください)"; pause_exit 1; }
command -v xcodebuild >/dev/null || { echo "✖ Xcode が見つかりません"; pause_exit 1; }

# --- 1) ダウンロード ---------------------------------------------------
if [ ! -d "$PROJECT_DIR/.git" ]; then
  if [ -e "$PROJECT_DIR" ]; then
    echo "✖ $PROJECT_DIR は既に存在しますが git リポジトリではありません。PROJECT_DIR を変更してください。"
    pause_exit 1
  fi
  echo "▶ ダウンロード中(初回): $REPO_URL"
  git clone --branch "$BRANCH" "$REPO_URL" "$PROJECT_DIR" \
    || { echo "✖ ダウンロードに失敗しました(URL・ブランチ名・GitHub へのログインを確認してください)"; pause_exit 1; }
  cd "$PROJECT_DIR" || pause_exit 1
else
  cd "$PROJECT_DIR" || { echo "✖ プロジェクトを開けません: $PROJECT_DIR"; pause_exit 1; }

  # Xcode で Team などを設定するとプロジェクトファイルが書き換わり pull の邪魔になるため、
  # 先に値を読み取っておき、ビルド時のオプションとして渡す
  LOCAL_TEAM=$(read_build_setting DEVELOPMENT_TEAM "$PBXPROJ_REL")
  LOCAL_BUNDLE=$(read_build_setting PRODUCT_BUNDLE_IDENTIFIER "$PBXPROJ_REL")

  if [ -n "$(git status --porcelain --untracked-files=no)" ]; then
    STASH_MSG="ChordEar-Update 自動退避 $(date '+%Y-%m-%d %H:%M:%S')"
    git stash push -m "$STASH_MSG" >/dev/null \
      || { echo "✖ ローカルの変更を退避できませんでした"; pause_exit 1; }
    echo "ℹ ローカルの変更を退避しました(戻すには: cd \"$PROJECT_DIR\" && git stash pop)"
  fi

  echo "▶ 最新版をダウンロード中: $BRANCH"
  git fetch origin "$BRANCH" \
    || { echo "✖ ダウンロードに失敗しました(ネットワーク・GitHub へのログインを確認してください)"; pause_exit 1; }
  if [ "$(git rev-parse --abbrev-ref HEAD)" != "$BRANCH" ]; then
    git checkout "$BRANCH" 2>/dev/null || git checkout -b "$BRANCH" --track "origin/$BRANCH" \
      || { echo "✖ ブランチ $BRANCH に切り替えられませんでした"; pause_exit 1; }
  fi
  git merge --ff-only "origin/$BRANCH" >/dev/null \
    || { echo "✖ 最新版を反映できませんでした(手元に独自のコミットがあります)。"; \
         echo "  手元の変更が不要なら: cd \"$PROJECT_DIR\" && git reset --hard origin/$BRANCH"; pause_exit 1; }
fi
echo "✔ バージョン: $(git log -1 --format='%h %s (%cd)' --date=format:'%Y-%m-%d %H:%M')"

# --- 署名に使う Team ID / Bundle ID を決める --------------------------
SAVED_TEAM=""; SAVED_BUNDLE=""
if [ -f "$SIGNING_CACHE" ]; then
  SAVED_TEAM=$(sed -n 's/^TEAM_ID=//p' "$SIGNING_CACHE" | head -1)
  SAVED_BUNDLE=$(sed -n 's/^BUNDLE_ID=//p' "$SIGNING_CACHE" | head -1)
fi
[ -z "$TEAM_ID" ] && TEAM_ID="$LOCAL_TEAM"
[ -z "$TEAM_ID" ] && TEAM_ID="$SAVED_TEAM"
if [ -z "$TEAM_ID" ]; then
  # キーチェーンの開発証明書(Apple Development)から Team ID(OU)を取り出す
  TEAM_ID=$(security find-certificate -c "Apple Development" -p 2>/dev/null \
    | openssl x509 -noout -subject 2>/dev/null \
    | grep -Eo 'OU ?= ?[A-Z0-9]{10}' | head -1 | grep -Eo '[A-Z0-9]{10}$')
fi
[ -z "$BUNDLE_ID" ] && BUNDLE_ID="$LOCAL_BUNDLE"
[ -z "$BUNDLE_ID" ] && BUNDLE_ID="$SAVED_BUNDLE"
[ -z "$BUNDLE_ID" ] && BUNDLE_ID="$DEFAULT_BUNDLE_ID"
printf 'TEAM_ID=%s\nBUNDLE_ID=%s\n' "$TEAM_ID" "$BUNDLE_ID" > "$SIGNING_CACHE"

if [ -n "$TEAM_ID" ]; then
  echo "✔ Team ID: $TEAM_ID"
else
  echo "⚠ Team ID を検出できませんでした。Xcode で一度 Run するか、スクリプトの TEAM_ID を設定してください。"
fi
echo "✔ Bundle ID: $BUNDLE_ID"

# --- 2) 接続中の実機(シミュレータ・オフライン端末を除く)の UDID を取得 ---
UDID=$(xcrun xctrace list devices 2>/dev/null \
  | awk '/== Devices Offline ==|== Simulators ==/{exit} {print}' \
  | grep -Eo '\(([0-9A-Fa-f]{8}-[0-9A-Fa-f]{16}|[0-9A-Fa-f]{40})\)' \
  | tr -d '()' | head -1)

if [ -z "$UDID" ]; then
  echo "✖ 接続中の iPhone が見つかりません。"
  echo "  ケーブル接続・端末のロック解除・「このコンピュータを信頼」・デベロッパモードを確認してください。"
  pause_exit 1
fi
echo "✔ デバイス: $UDID"

# --- 3) ビルド(自動署名の更新を許可)---------------------------------
BUILD_ARGS=(PRODUCT_BUNDLE_IDENTIFIER="$BUNDLE_ID")
[ -n "$TEAM_ID" ] && BUILD_ARGS+=(DEVELOPMENT_TEAM="$TEAM_ID")
DERIVED_DATA="$PROJECT_DIR/build"

echo "▶ ビルド中...(初回は数分かかります)"
xcodebuild \
  -project ChordEar.xcodeproj \
  -scheme "$SCHEME" \
  -configuration "$CONFIGURATION" \
  -destination "id=$UDID" \
  -derivedDataPath "$DERIVED_DATA" \
  -allowProvisioningUpdates \
  -quiet \
  "${BUILD_ARGS[@]}" \
  build || { echo "✖ ビルドに失敗しました(上のエラー、署名/Team ID/Bundle ID の設定を確認してください)"; pause_exit 1; }

APP_PATH="$DERIVED_DATA/Build/Products/$CONFIGURATION-iphoneos/ChordEar.app"
if [ ! -d "$APP_PATH" ]; then
  echo "✖ ビルド成果物が見つかりません: $APP_PATH"
  pause_exit 1
fi
echo "✔ アプリ: $APP_PATH"

# --- 4) インストール --------------------------------------------------
echo "▶ インストール中..."
xcrun devicectl device install app --device "$UDID" "$APP_PATH" \
  || { echo "✖ インストールに失敗しました。Xcode から Run(⌘R)してください"; pause_exit 1; }

# --- 5) 起動(失敗しても無視)----------------------------------------
echo "▶ 起動中..."
xcrun devicectl device process launch --device "$UDID" "$BUNDLE_ID" >/dev/null 2>&1 || true

echo "✅ 完了しました!"
pause_exit 0
