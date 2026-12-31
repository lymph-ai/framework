#!/bin/sh
# Fake `blood` executable for lymph.cli tests. Logs argv (one per line) to
# $FAKE_BLOOD_LOG and exits with $FAKE_BLOOD_EXIT (default 0).
printf '%s\n' "$@" >> "$FAKE_BLOOD_LOG"
exit "${FAKE_BLOOD_EXIT:-0}"
