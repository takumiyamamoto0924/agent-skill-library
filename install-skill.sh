#!/usr/bin/env bash
# install-skill.sh - agent-skill-library からスキルをホストマシンに導入する
#
# 使い方:
#   ./install-skill.sh                        # 利用可能なスキル一覧を表示
#   ./install-skill.sh <name>                 # 指定スキルをインストール
#   ./install-skill.sh <name1> <name2> ...    # 複数スキルを一括インストール
#   ./install-skill.sh --force <name>         # 既存スキルを強制上書き
#   ./install-skill.sh --diff <name>          # インストール前に差分を確認

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILLS_DIR="${SCRIPT_DIR}/skills"
CLAUDE_SKILLS_DIR="${HOME}/.claude/skills"

# ---- カラー出力 ----
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
CYAN='\033[0;36m'
RESET='\033[0m'

info()    { echo -e "${GREEN}[install]${RESET} $*"; }
warn()    { echo -e "${YELLOW}[warn]${RESET}   $*"; }
error()   { echo -e "${RED}[error]${RESET}  $*" >&2; }
header()  { echo -e "${CYAN}$*${RESET}"; }

# ---- ヘルパー関数 ----

# スキルファイルを検索して返す（見つからなければ空文字）
find_skill_file() {
  local name="$1"
  find "$SKILLS_DIR" -name "${name}.md" 2>/dev/null | head -1
}

# 利用可能なスキル一覧を表示
list_skills() {
  header "利用可能なスキル (${SKILLS_DIR}):"
  echo ""

  local found=0
  while IFS= read -r file; do
    local category
    category=$(basename "$(dirname "$file")")
    local name
    name=$(basename "$file" .md)
    local dest="${CLAUDE_SKILLS_DIR}/${name}/SKILL.md"
    local status

    if [ -f "$dest" ]; then
      # 差分があるか確認
      if diff -q "$file" "$dest" >/dev/null 2>&1; then
        status="${GREEN}[installed]${RESET}"
      else
        status="${YELLOW}[outdated]${RESET}"
      fi
    else
      status="[not installed]"
    fi

    printf "  %-30s %-12s %b\n" "${name}" "(${category})" "$status"
    found=1
  done < <(find "$SKILLS_DIR" -name "*.md" | sort)

  if [ "$found" -eq 0 ]; then
    warn "スキルファイルが見つかりません: ${SKILLS_DIR}"
  fi

  echo ""
  echo "使い方:"
  echo "  $0 <name>                  # インストール"
  echo "  $0 <name1> <name2>         # 複数インストール"
  echo "  $0 --force <name>          # 強制上書き"
  echo "  $0 --diff <name>           # 差分を確認してからインストール"
}

# 1スキルをインストール
install_skill() {
  local name="$1"
  local force="$2"
  local show_diff="$3"

  local skill_file
  skill_file=$(find_skill_file "$name")

  if [ -z "$skill_file" ]; then
    error "スキル '${name}' が見つかりません（skills/ 配下に ${name}.md が存在するか確認してください）"
    return 1
  fi

  local dest_dir="${CLAUDE_SKILLS_DIR}/${name}"
  local dest_file="${dest_dir}/SKILL.md"

  # 既存スキルのチェック
  if [ -f "$dest_file" ]; then
    if diff -q "$skill_file" "$dest_file" >/dev/null 2>&1; then
      info "${name}: 既に最新版がインストール済みです（スキップ）"
      return 0
    fi

    if [ "$show_diff" = "true" ]; then
      header "--- 差分 (${name}) ---"
      diff --color=always "$dest_file" "$skill_file" || true
      echo ""
      read -rp "上書きしますか？ [y/N] " answer
      if [[ ! "$answer" =~ ^[Yy]$ ]]; then
        warn "${name}: キャンセルしました"
        return 0
      fi
    elif [ "$force" != "true" ]; then
      warn "${name}: 既にインストール済みです（更新するには --force または --diff オプションを使用）"
      return 1
    fi
  fi

  mkdir -p "$dest_dir"
  cp "$skill_file" "$dest_file"
  info "${name}: インストール完了 → ${dest_file}"
}

# ---- メイン処理 ----
main() {
  if [ $# -eq 0 ] || [ "${1:-}" = "--list" ] || [ "${1:-}" = "-l" ]; then
    list_skills
    return 0
  fi

  local force=false
  local show_diff=false
  local skills=()

  for arg in "$@"; do
    case "$arg" in
      --force|-f)  force=true ;;
      --diff|-d)   show_diff=true ;;
      --list|-l)   list_skills; return 0 ;;
      --help|-h)
        echo "使い方: $0 [--force] [--diff] <skill-name>..."
        echo "        $0 --list"
        return 0
        ;;
      -*)
        error "不明なオプション: ${arg}"
        return 1
        ;;
      *)
        skills+=("$arg")
        ;;
    esac
  done

  if [ ${#skills[@]} -eq 0 ]; then
    error "スキル名を指定してください"
    list_skills
    return 1
  fi

  local success=0
  local fail=0

  for skill in "${skills[@]}"; do
    if install_skill "$skill" "$force" "$show_diff"; then
      success=$((success + 1))
    else
      fail=$((fail + 1))
    fi
  done

  echo ""
  if [ "$fail" -gt 0 ]; then
    warn "完了: ${success} 件成功 / ${fail} 件失敗"
    return 1
  else
    info "完了: ${success} 件成功"
  fi
}

main "$@"
