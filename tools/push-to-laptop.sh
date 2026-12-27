#!/bin/sh
# Push the current commit to the laptop gate as refs/heads/agent/<name>.
# Usage: tools/push-to-laptop.sh <gate-url-with-secret> [agent-name]
# Example: tools/push-to-laptop.sh 'https://vm:SECRET@abc.trycloudflare.com/shotsearch.git' session-1
set -e
if [ $# -lt 1 ]; then
  echo "usage: $0 <gate-url-with-secret> [agent-name]" >&2
  exit 1
fi
URL="$1"
NAME="${2:-$(git rev-parse --abbrev-ref HEAD)}"
case "$NAME" in
  agent/*) REF="refs/heads/$NAME" ;;
  *) REF="refs/heads/agent/$NAME" ;;
esac
git remote remove laptop 2>/dev/null || true
git remote add laptop "$URL"
git push laptop "HEAD:$REF"
echo "Pushed to $REF — check GitHub for the branch, then open a PR into main."
