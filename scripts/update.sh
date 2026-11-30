#!/bin/sh
# Update Nordlys from its git checkout, run pending migrations, and reload
# running session services.
#
#   nordlys-update [--no-pull] [--repo PATH]
set -eu

pull=1
repo=${NORDLYS_REPO:-}
while [ $# -gt 0 ]; do
    case $1 in
        --no-pull) pull=0 ;;
        --repo) repo=$2; shift ;;
        -h|--help) sed -n '2,6p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "nordlys-update: unknown option $1" >&2; exit 2 ;;
    esac
    shift
done

if [ -z "$repo" ]; then
    here=$(cd "$(dirname "$0")/.." && pwd)
    if [ -d "$here/.git" ] && [ -f "$here/scripts/build-all.sh" ]; then
        repo=$here
    elif [ -d "$PWD/.git" ] && [ -f "$PWD/scripts/build-all.sh" ]; then
        repo=$PWD
    else
        echo "nordlys-update: pass --repo PATH or run from a Nordlys checkout" >&2
        exit 1
    fi
fi

cd "$repo"
old_head=$(git rev-parse HEAD)
if [ "$pull" -eq 1 ]; then
    git pull --ff-only
    sh "$repo/scripts/build-all.sh" --pull
else
    sh "$repo/scripts/build-all.sh"
fi
new_head=$(git rev-parse HEAD)

extra=
if command -v nordlys-vm-agent >/dev/null 2>&1; then
    extra=--vm-guest
fi
sudo "$repo/scripts/install.sh" $extra

# Run numbered migrations once per user.
state_dir="${XDG_STATE_HOME:-$HOME/.local/state}/nordlys"
mkdir -p "$state_dir"
ledger="$state_dir/migrations"
touch "$ledger"

if [ -d "$repo/scripts/migrations" ]; then
    for m in "$repo"/scripts/migrations/*.sh; do
        [ -f "$m" ] || continue
        name=$(basename "$m")
        if ! grep -qxF "$name" "$ledger"; then
            echo "nordlys-update: running migration $name"
            sh "$m"
            echo "$name" >>"$ledger"
        fi
    done
fi

if command -v systemctl >/dev/null 2>&1; then
    systemctl --user daemon-reload || true
    if systemctl --user is-active --quiet nordlys-session.target 2>/dev/null; then
        systemctl --user restart nordlys-session.target || true
    fi
fi

if [ "$old_head" != "$new_head" ]; then
    echo "Updated Nordlys:"
    git log --oneline "$old_head..$new_head"
else
    echo "Nordlys is up to date ($new_head)."
fi
