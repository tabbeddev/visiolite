#!/usr/bin/env bash
# Xsetup - run as root before the login dialog appears
# Visiolite uses it to check for missing home directories
set -euo pipefail

SKEL_DIR="/etc/skel"

while IFS=: read -r username _ uid gid _ homedir _; do
    if ! [[ "$uid" =~ ^[0-9]+$ ]] || ! [[ "$gid" =~ ^[0-9]+$ ]]; then
        continue
    fi
    if (( uid < 1000 || uid >= 65534 )); then
        continue
    fi
    if [ -z "$homedir" ] || [ "$homedir" = "/" ]; then
        continue
    fi

    # Directory missing
    if [ ! -d "$homedir" ]; then
        rm -rf "$homedir"
        mkdir -p "$homedir"
        if [ -d "$SKEL_DIR" ]; then
            cp -a "$SKEL_DIR/." "$homedir/"
        fi
        chown -R "${uid}:${gid}" "$homedir"
        chmod 0700 "$homedir"
        continue
    fi

    # Directory empty
    if [ -z "$(ls -A "$homedir" 2>/dev/null)" ] && [ -d "$SKEL_DIR" ]; then
        cp -a "$SKEL_DIR/." "$homedir/"
        chown -R "${uid}:${gid}" "$homedir"
    fi
done < <(getent passwd)