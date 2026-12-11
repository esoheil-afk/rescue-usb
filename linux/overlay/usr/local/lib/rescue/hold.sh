#!/usr/bin/env bash
# Run a rescue tool, then keep its window open until Enter is pressed (used by the desktop icons).
"$@"
echo; read -rp "Done. Press Enter to close this window." _
