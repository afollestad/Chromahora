#!/bin/sh
set -eu

git_dir=$(git rev-parse --path-format=absolute --git-common-dir)
hooks_dir=$(git rev-parse --path-format=absolute --git-path hooks)
pre_commit="$hooks_dir/pre-commit"

# `core.hooksPath` can name a folder every repo shares, where this hook would run in all of them.
case "$hooks_dir/" in
  "$git_dir"/*) ;;
  *)
    echo "error: git's hooks folder is $hooks_dir, outside this repo's git folder, so the pre-commit hook wasn't installed. Remove the pre-commit there if an earlier setup of this repo left it. To lint before each commit, have a hook of your own run ./scripts/lint.sh where a repo has it." >&2
    exit 1
    ;;
esac

if [ -e "$pre_commit" ] || [ -L "$pre_commit" ]; then
  # The hashes are this script's own hooks from before they named it.
  if ! grep -q "scripts/install-git-hooks.sh" "$pre_commit" 2>/dev/null; then
    case "$(git hash-object --no-filters "$pre_commit" 2>/dev/null)" in
      b02d1ff67b6bdc61a4617ee823d2f8b69609285c | 9eefdd19f43f7255e59d0aa9376bf3a5c41ba671) ;;
      *)
        echo "error: $pre_commit is another hook, so this repo's wasn't installed. Run ./scripts/lint.sh from it, or remove it and rerun this script." >&2
        exit 1
        ;;
    esac
  fi
fi

mkdir -p "$hooks_dir"

cat > "$pre_commit" <<'HOOK'
#!/bin/sh
# Installed by `scripts/install-git-hooks.sh`, which overwrites any changes made here.
set -eu

repo_root=$(git rev-parse --show-toplevel)
cd "$repo_root"

# Branches without the app, like `gh-pages`, have no lint script and nothing for it to lint.
if [ -f ./scripts/lint.sh ]; then
  ./scripts/lint.sh --quiet
fi
git diff --cached --check
HOOK

chmod +x "$pre_commit"

echo "Installed git pre-commit hook."
