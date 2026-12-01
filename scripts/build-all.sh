#!/bin/sh
# Clone (if missing) and build all Nordlys component repositories into
# ./target/release so scripts/install.sh can install them in one step.
#
#   scripts/build-all.sh [--pull] [--org https://github.com/nordlys-de]
set -eu

pull=0
org="https://github.com/nordlys-de"
while [ $# -gt 0 ]; do
    case $1 in
        --pull) pull=1 ;;
        --org) org=$2; shift ;;
        -h|--help) sed -n '2,6p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "build-all.sh: unknown option $1" >&2; exit 2 ;;
    esac
    shift
done

root=$(cd "$(dirname "$0")/.." && pwd)
parent=$(dirname "$root")
export CARGO_TARGET_DIR="$root/target"

repos="nordlys-core nordlys-comp nordlys-shell nordlys-settings nordlys-theme"
for repo in $repos; do
    dir="$parent/$repo"
    if [ ! -d "$dir/.git" ]; then
        echo "==> Cloning $org/$repo.git into $dir"
        git clone "$org/$repo.git" "$dir"
    elif [ "$pull" -eq 1 ]; then
        echo "==> Updating $repo"
        git -C "$dir" pull --ff-only
    fi
done

echo "==> Building nordlysctl (nordlys-core)"
(cd "$parent/nordlys-core" && cargo build --release -p nordlysctl)

for repo in nordlys-comp nordlys-shell nordlys-settings nordlys-theme; do
    echo "==> Building $repo"
    (cd "$parent/$repo" && cargo build --release \
        --config "patch.\"https://github.com/nordlys-de/nordlys-core.git\".nordlys-config.path=\"$parent/nordlys-core/crates/nordlys-config\"" \
        --config "patch.\"https://github.com/nordlys-de/nordlys-core.git\".nordlys-ipc.path=\"$parent/nordlys-core/crates/nordlys-ipc\"" \
        --config "patch.\"https://github.com/nordlys-de/nordlys-core.git\".nordlys-stage.path=\"$parent/nordlys-core/crates/nordlys-stage\"")
done

echo "All binaries built in $CARGO_TARGET_DIR/release"
