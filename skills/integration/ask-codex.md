# Codex コードレビュースキル

## 概要

tmuxが使える環境ではペイン分割してCodexの実行をリアルタイム表示しながら結果を受け取る。
tmuxが使えない環境（Windows ネイティブ）では直接実行してキャプチャするフォールバックに切り替える。
`--save` オプション付きで結果をファイル保存も可能（デフォルト: オフ）。

## 対応環境

| 環境 | 動作モード |
|------|-----------|
| macOS / Linux | tmux ペイン分割（リアルタイム表示） |
| WSL (Windows) | tmux ペイン分割（リアルタイム表示） |
| Windows ネイティブ | 直接実行＋キャプチャ（ビジュアルなし） |

Windows ユーザーには WSL の利用を推奨。

## 使い方

```
/ask-codex [Codexへの指示] [--save]
```

例:
- `/ask-codex 未コミットの変更をレビューして`
- `/ask-codex セキュリティの観点で確認して --save`

## 手順

### 1. 引数のパース

```bash
RAW_ARGS="$ARGUMENTS"

SAVE_OUTPUT=false
if echo "$RAW_ARGS" | grep -q -- '--save'; then
  SAVE_OUTPUT=true
  PROMPT=$(echo "$RAW_ARGS" | sed 's/--save//' | xargs)
else
  PROMPT="$RAW_ARGS"
fi
```

### 2. 環境判定

```bash
if [ -n "$TMUX" ] && command -v tmux >/dev/null 2>&1; then
  USE_TMUX=true
else
  USE_TMUX=false
fi
```

### 3. 実行コマンドの組み立て

```bash
# 汎用プロンプト
BASE_CMD="codex exec '$PROMPT'"

# コードレビュー（未コミット変更）
BASE_CMD="codex review --uncommitted '$PROMPT'"

# コードレビュー（ブランチ差分）
BASE_CMD="codex review --base main '$PROMPT'"
```

```bash
SAVE_FILE="codex-output-$(date +%Y%m%d-%H%M%S).txt"

if [ "$SAVE_OUTPUT" = "true" ]; then
  FULL_CMD="${BASE_CMD} 2>&1 | tee ${SAVE_FILE}; echo '__CODEX_DONE__'"
else
  FULL_CMD="${BASE_CMD} 2>&1; echo '__CODEX_DONE__'"
fi
```

### 4a. tmuxあり（macOS・Linux・WSL）

```bash
# 一時スクリプトに書き出してクォート問題を回避
SCRIPT=$(mktemp /tmp/codex-run.XXXXXX.sh)
cat > "$SCRIPT" << SCRIPT_EOF
#!/bin/zsh
${FULL_CMD}
exec \$SHELL
SCRIPT_EOF
chmod +x "$SCRIPT"

CODEX_PANE=$(tmux split-window -h -P -F '#{pane_id}' "zsh $SCRIPT")

# 完了マーカーが現れるまでポーリング
while true; do
  OUTPUT=$(tmux capture-pane -t "$CODEX_PANE" -p -S -500)
  if echo "$OUTPUT" | grep -q '__CODEX_DONE__'; then break; fi
  sleep 1
done

RESULT=$(tmux capture-pane -t "$CODEX_PANE" -p -S -500)
```

### 4b. tmuxなし（Windows ネイティブ）

```bash
TMPFILE=$(mktemp 2>/dev/null || echo "$TEMP/codex-output-$$.txt")

eval "$BASE_CMD" 2>&1 | tee "$TMPFILE"
RESULT=$(cat "$TMPFILE")

if [ "$SAVE_OUTPUT" = "false" ]; then
  rm -f "$TMPFILE"
fi
```

### 5. 結果の整理と報告

1. 指摘事項を重大度別（Must Fix / Should Fix / Consider）に整理して報告
2. 修正すべき点があれば確認を取り、必要に応じて修正を実施
3. 修正後に再度スキルを呼び出して問題が解消されたか確認

## 注意事項

- `codex` コマンドがインストール・認証済みであること
- プロンプトにシングルクォートが含まれる場合は適切にエスケープすること
- Windows ネイティブ環境では `tee` が使えない場合がある（Git Bash・MSYS2 なら使える）
