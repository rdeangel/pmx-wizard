#!/bin/bash
# build.sh — bundle pmx-wizard.sh + lib/*.sh into one standalone script: dist/pmx-wizard.sh
# Module order is taken from the orchestrator itself: every line starting with
#   source "$PMXWIZ_LIB_DIR/<name>.sh"
# is replaced, in place, by the contents of lib/<name>.sh. Nothing else changes, so the bundle runs the exact
# statement sequence the split tree runs.
set -euo pipefail
cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")"
out="dist/pmx-wizard.sh"
mkdir -p dist
awk '
    /^source "\$PMXWIZ_LIB_DIR\/[a-z_]+\.sh"/ {
        f = $2; gsub(/"/, "", f); sub(/^\$PMXWIZ_LIB_DIR\//, "lib/", f)
        print "# ---- begin " f " ----"
        n = 0
        while ((r = (getline line < f)) > 0) { n++; print line }
        if (r < 0 || n == 0) { print "build.sh: cannot read " f > "/dev/stderr"; exit 1 }
        close(f)
        print "# ---- end " f " ----"
        next
    }
    { print }
' pmx-wizard.sh > "$out.tmp"
bash -n "$out.tmp"
if grep -nE '^[[:space:]]*(source|\.)[[:space:]]+"?\$\{?PMXWIZ_LIB_DIR\}?/' "$out.tmp"; then
    echo "build.sh: un-substituted lib source line survived into $out.tmp" >&2
    exit 1
fi
mv "$out.tmp" "$out"
chmod +x "$out"
echo "built $out ($(wc -l < "$out") lines)" >&2
