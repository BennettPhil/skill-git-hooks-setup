#!/usr/bin/env bash
set -euo pipefail

# git-hooks-setup: install and manage git hooks

usage() {
  cat <<'EOF'
Usage: git-hooks-setup <command> [options]

Commands:
  init           Create .githooks/ with default hooks
  install        Configure git to use .githooks/
  list           Show installed hooks
  add <type>     Add a specific hook (pre-commit, pre-push, commit-msg)
  --help         Show this help message

Must be run inside a git repository.
EOF
}

if [[ $# -eq 0 ]]; then
  usage
  exit 1
fi

COMMAND="$1"
shift

if ! git rev-parse --git-dir > /dev/null 2>&1; then
  echo "Error: not a git repository" >&2
  exit 1
fi

REPO_ROOT=$(git rev-parse --show-toplevel)
HOOKS_DIR="$REPO_ROOT/.githooks"

create_pre_commit() {
  cat > "$HOOKS_DIR/pre-commit" << 'HOOK'
#!/usr/bin/env bash
set -euo pipefail

echo "Running pre-commit checks..."

# Check for trailing whitespace
if git diff --cached --check 2>/dev/null; then
  echo "  Whitespace check: OK"
else
  echo "  Whitespace check: FAILED (trailing whitespace found)"
  exit 1
fi

# Check for debug statements
PATTERNS="console\.log\|debugger\|binding\.pry\|import pdb\|breakpoint()"
if git diff --cached --name-only | xargs grep -l "$PATTERNS" 2>/dev/null; then
  echo "  Warning: debug statements found in staged files"
fi

# Check for large files (> 5MB)
LARGE_FILES=$(git diff --cached --name-only --diff-filter=ACM | while read -r f; do
  size=$(wc -c < "$f" 2>/dev/null || echo 0)
  if [ "$size" -gt 5242880 ]; then
    echo "  $f ($(echo "scale=1; $size / 1048576" | bc)MB)"
  fi
done)

if [ -n "$LARGE_FILES" ]; then
  echo "  Warning: large files staged:"
  echo "$LARGE_FILES"
fi

echo "Pre-commit checks passed"
HOOK
  chmod +x "$HOOKS_DIR/pre-commit"
}

create_pre_push() {
  cat > "$HOOKS_DIR/pre-push" << 'HOOK'
#!/usr/bin/env bash
set -euo pipefail

echo "Running pre-push checks..."

# Run tests if a test command exists
if [ -f "package.json" ] && grep -q '"test"' package.json; then
  echo "  Running npm test..."
  npm test --silent 2>&1 || { echo "Tests failed. Push aborted."; exit 1; }
elif [ -f "Makefile" ] && grep -q '^test:' Makefile; then
  echo "  Running make test..."
  make test 2>&1 || { echo "Tests failed. Push aborted."; exit 1; }
elif [ -f "pytest.ini" ] || [ -f "setup.py" ] || [ -f "pyproject.toml" ]; then
  if command -v pytest &>/dev/null; then
    echo "  Running pytest..."
    pytest --quiet 2>&1 || { echo "Tests failed. Push aborted."; exit 1; }
  fi
fi

echo "Pre-push checks passed"
HOOK
  chmod +x "$HOOKS_DIR/pre-push"
}

create_commit_msg() {
  cat > "$HOOKS_DIR/commit-msg" << 'HOOK'
#!/usr/bin/env bash
set -euo pipefail

MSG_FILE="$1"
MSG=$(head -1 "$MSG_FILE")

# Conventional commit pattern: type(scope): description
PATTERN="^(feat|fix|docs|style|refactor|perf|test|build|ci|chore|revert)(\([a-zA-Z0-9_-]+\))?(!)?: .+"

if ! echo "$MSG" | grep -qE "$PATTERN"; then
  echo "Error: commit message does not follow conventional commit format" >&2
  echo "" >&2
  echo "Expected: <type>(<scope>): <description>" >&2
  echo "Types: feat, fix, docs, style, refactor, perf, test, build, ci, chore, revert" >&2
  echo "" >&2
  echo "Examples:" >&2
  echo "  feat: add user authentication" >&2
  echo "  fix(api): handle null response" >&2
  echo "  docs: update README" >&2
  exit 1
fi

# Check message length
if [ ${#MSG} -gt 72 ]; then
  echo "Warning: commit message subject exceeds 72 characters (${#MSG} chars)" >&2
fi
HOOK
  chmod +x "$HOOKS_DIR/commit-msg"
}

case "$COMMAND" in
  init)
    mkdir -p "$HOOKS_DIR"
    create_pre_commit
    create_pre_push
    create_commit_msg
    echo "Created .githooks/ with default hooks:"
    echo "  pre-commit  — whitespace check, debug statement warning, large file check"
    echo "  pre-push    — auto-detects and runs test suite"
    echo "  commit-msg  — conventional commit message validation"
    echo ""
    echo "Run 'git-hooks-setup install' to activate them."
    ;;

  install)
    if [ ! -d "$HOOKS_DIR" ]; then
      echo "Error: .githooks/ not found. Run 'git-hooks-setup init' first." >&2
      exit 1
    fi
    git config core.hooksPath .githooks
    echo "Git hooks path set to .githooks/"
    echo "Hooks are now active."
    ;;

  list)
    if [ ! -d "$HOOKS_DIR" ]; then
      echo "No .githooks/ directory found"
      exit 0
    fi
    HOOKS_PATH=$(git config core.hooksPath 2>/dev/null || echo "")
    if [ "$HOOKS_PATH" = ".githooks" ]; then
      echo "Status: ACTIVE (core.hooksPath = .githooks)"
    else
      echo "Status: INACTIVE (run 'git-hooks-setup install' to activate)"
    fi
    echo ""
    echo "Hooks:"
    for hook in "$HOOKS_DIR"/*; do
      [ -f "$hook" ] || continue
      name=$(basename "$hook")
      if [ -x "$hook" ]; then
        echo "  $name (executable)"
      else
        echo "  $name (not executable)"
      fi
    done
    ;;

  add)
    if [[ $# -eq 0 ]]; then
      echo "Error: specify hook type (pre-commit, pre-push, commit-msg)" >&2
      exit 1
    fi
    HOOK_TYPE="$1"
    mkdir -p "$HOOKS_DIR"
    case "$HOOK_TYPE" in
      pre-commit) create_pre_commit; echo "Created .githooks/pre-commit" ;;
      pre-push)   create_pre_push; echo "Created .githooks/pre-push" ;;
      commit-msg) create_commit_msg; echo "Created .githooks/commit-msg" ;;
      *)          echo "Error: unknown hook type '$HOOK_TYPE'" >&2; exit 1 ;;
    esac
    ;;

  --help|-h|help)
    usage
    ;;

  *)
    echo "Error: unknown command '$COMMAND'" >&2
    usage >&2
    exit 1
    ;;
esac
