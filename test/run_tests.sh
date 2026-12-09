#!/usr/bin/env bash
# Runs the gdUnit4 suites inside Pixelorama on a virtual X server, with its own user data and
# settings. Usage: GODOT_BIN=/path/to/godot test/run_tests.sh [gdUnit4 options]
# With no options, every suite in test/ runs. Reports go to reports/ (JUnit XML and HTML).
set -euo pipefail
cd "$(dirname "$0")/.."
godot=${GODOT_BIN:?Set GODOT_BIN to the Godot executable}
options=${*:-"-a res://test"}
work=$(mktemp -d)

restore() {
	rm -f override.cfg
	if [ -e "$work/override.cfg" ]; then mv "$work/override.cfg" override.cfg; fi
	rm -rf "$work"
}
trap restore EXIT
if [ -e override.cfg ]; then mv override.cfg "$work/override.cfg"; fi
printf '[application]\n\nrun/main_loop_type="PixeloramaTestRunner"\n' > override.cfg

export XDG_DATA_HOME="$work/data" XDG_CONFIG_HOME="$work/config" GDUNIT_ARGS="$options"
"$godot" --headless --import --path . > "$work/import.log" 2>&1 || {
	cat "$work/import.log"
	exit 1
}
xvfb-run -a -s "-screen 0 1920x1080x24" "$godot" --display-driver x11 --path .
