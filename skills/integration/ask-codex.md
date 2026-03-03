# Codex コードレビュースキル

## 概要

tmuxペインにCodexの実行をリアルタイム表示しながら、AIエージェントがCodexへプロンプトを送信して結果を受け取る。
`--save` オプション付きで結果をファイル保存も可能（デフォルト: オフ）。

## 使い方

```
/ask-codex [Codexへの指示] [--save]
```

例:
- `/ask-codex 未コミットの変更をレビューして`
- `/ask-codex セキュリティの観点で確認して --save`
- `/ask-codex こんにちは`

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

### 2. 実行コマンドの組み立て

用途に応じてコマンドを選択：

```bash
# 汎用プロンプト（挨拶・質問・タスク指示など）
BASE_CMD="codex exec '$PROMPT'"

# コードレビュー（未コミット変更）
BASE_CMD="codex review --uncommitted '$PROMPT'"

# コードレビュー（ブランチ差分）
BASE_CMD="codex review --base main '$PROMPT'"
```

`--save` が有効な場合：

```bash
SAVE_FILE="codex-output-$(date +%Y%m%d-%H%M%S).txt"

if [ "$SAVE_OUTPUT" = "true" ]; then
  FULL_CMD="${BASE_CMD} 2>&1 | tee ${SAVE_FILE}; echo '__CODEX_DONE__'"
else
  FULL_CMD="${BASE_CMD} 2>&1; echo '__CODEX_DONE__'"
fi
```

### 3. tmuxペインで実行

日本語や特殊文字のクォーティング問題を避けるため、一時スクリプトに書き出して実行：

```bash
SCRIPT=$(mktemp /tmp/codex-run.XXXXXX.sh)
cat > "$SCRIPT" << SCRIPT_EOF
#!/bin/zsh
${FULL_CMD}
exec \$SHELL
SCRIPT_EOF
chmod +x "$SCRIPT"

# 右側にペインを分割してCodexを実行
# exec $SHELL でコマンド終了後もペインを維持する
CODEX_PANE=$(tmux split-window -h -P -F '#{pane_id}' "zsh $SCRIPT")
```

### 4. 完了待機

```bash
while true; do
  OUTPUT=$(tmux capture-pane -t "$CODEX_PANE" -p -S -500)
  if echo "$OUTPUT" | grep -q '__CODEX_DONE__'; then
    break
  fi
  sleep 1
done
```

### 5. 結果の取得

```bash
RESULT=$(tmux capture-pane -t "$CODEX_PANE" -p -S -500)
echo "$RESULT"
```

### 6. 結果への対応

1. 指摘事項を重大度別（Must Fix / Should Fix / Consider）に整理して報告
2. 修正すべき点があれば確認を取り、必要に応じて修正を実施
3. 修正後に再度スキルを呼び出して問題が解消されたか確認

## 出力イメージ

```
┌─────────────────┬─────────────────┐
│  Claude Code    │   Codex出力     │
│  (作業中)       │ > codex exec    │
│                 │ thinking...     │
│                 │ レビュー結果:   │
│                 │ - 問題点1       │
│                 │ __CODEX_DONE__  │
└─────────────────┴─────────────────┘
```

## 注意事項

- tmuxセッション内で実行していること
- `codex` コマンドがインストール・認証済みであること
- プロンプトにシングルクォートが含まれる場合は適切にエスケープすること
- Codexの実行時間はコードの規模によって数十秒かかる場合がある
