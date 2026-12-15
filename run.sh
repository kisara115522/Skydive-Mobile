#!/bin/zsh
set -euo pipefail
cd "${0:A:h}"
umask 077
mkdir -p .build
if [[ ! -x .build/capture || mac/Capture.swift -nt .build/capture ]]; then
  xcrun swiftc -parse-as-library -O -warnings-as-errors mac/Capture.swift -o .build/capture
fi
if [[ "${1:-}" == --list ]]; then
  exec .build/capture --list
fi
uv sync --python 3.13 --frozen --no-build --quiet
exec .venv/bin/python relay.py "$@"
