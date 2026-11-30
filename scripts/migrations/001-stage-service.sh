#!/bin/sh
# Migration 001: reload systemd user units for nordlys-shell@stage.service.
set -eu
if command -v systemctl >/dev/null 2>&1; then
    systemctl --user daemon-reload || true
fi
