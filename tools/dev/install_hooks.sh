#!/usr/bin/env bash
# Installs .git/hooks/pre-push: warns (never blocks) when the showcase screenshots are stale.
set -eu
ROOT="$(git rev-parse --show-toplevel)"
HOOK="$(git rev-parse --git-path hooks/pre-push)"
mkdir -p "$(dirname "$HOOK")"
if [ -e "$HOOK" ] && ! grep -q pre_push_showcase "$HOOK"; then
	cp "$HOOK" "$HOOK.bak"; echo "existing pre-push saved as $HOOK.bak"
fi
LFS=0
{ [ -e "$HOOK.bak" ] && grep -q "git lfs pre-push" "$HOOK.bak"; } && LFS=1
{
cat <<'H'
#!/usr/bin/env bash
# omf2100: showcase screenshot reminder, never blocks (OMF_SKIP_SHOWCASE=1 to silence)
in="$(mktemp)"; trap 'rm -f "$in"' EXIT
cat > "$in"
root="$(git rev-parse --show-toplevel)"
[ -x "$root/tools/dev/pre_push_showcase.sh" ] && "$root/tools/dev/pre_push_showcase.sh" < "$in" || true
H
if [ "$LFS" = 1 ]; then
cat <<'H'
# Git LFS pre-push (kept from the previous hook)
command -v git-lfs >/dev/null 2>&1 || { echo "git-lfs not found" >&2; exit 2; }
git lfs pre-push "$@" < "$in"
exit $?
H
else
echo "exit 0"
fi
} > "$HOOK"
chmod +x "$HOOK" "$ROOT/tools/dev/pre_push_showcase.sh" "$ROOT/tools/dev/regen_showcase.sh"
echo "installed $HOOK"
