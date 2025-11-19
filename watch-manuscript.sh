#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$ROOT_DIR/paper_project"
PDF="$PROJECT_DIR/99_build/manuscript.pdf"

reload_pdf() {
  if command -v open >/dev/null 2>&1; then
    open -g "$PDF" >/dev/null 2>&1 || true
  elif command -v xdg-open >/dev/null 2>&1; then
    xdg-open "$PDF" >/dev/null 2>&1 || true
  fi
}

build_outputs() {
  make -C "$PROJECT_DIR" pdf && make -C "$PROJECT_DIR" docx
  reload_pdf
}

if ! command -v entr >/dev/null 2>&1; then
  echo "Error: entr command not found. Install via 'brew install entr' or similar." >&2
  exit 1
fi

watch_list=$(mktemp)
cat <<'LIST' > "$watch_list"
paper_project/manuscript.md
paper_project/template_biorxiv.tex
LIST

# Append actual figure files if they exist
find paper_project/03_figures -maxdepth 1 -type f \( -name 'Figure*.pdf' -o -name 'Figure*.png' \) >> "$watch_list" 2>/dev/null || true

cat "$watch_list" | entr -r sh -c "cd '$ROOT_DIR' && build_outputs"
