#!/usr/bin/env bash
# Imports the project, validates scripts and runs all automated tests.
set -euo pipefail
cd "$(dirname "$0")/.."
: "${GODOT:?set GODOT to the Godot binary}"
mkdir -p build

"$GODOT" --headless --editor --path . --import --quit > build/import.log 2>&1
if grep -E "SCRIPT ERROR|Parse Error" build/import.log; then
  echo "::error::project import or scripts failed"; exit 1
fi
if [ ! -s ".godot/imported/Vazirmatn.ttf-7b3df7d3981ae772c4bc1ad4774b5428.fontdata" ]; then
  echo "::error::Vazirmatn font was not imported"; cat build/import.log; exit 1
fi
if grep -E "SCRIPT ERROR|Parse Error" build/import.log; then
  echo "::error::project scripts failed to validate"; exit 1
fi

timeout 600 "$GODOT" --headless --path . res://tests/test_runner.tscn 2>&1 | tee build/tests.log
grep -q "TESTS: .* 0 failures" build/tests.log
if grep -E "SCRIPT ERROR" build/tests.log; then
  echo "::error::script errors during tests"; exit 1
fi

# Multiplayer: two real processes talking over ENet.
CODE="$(mktemp -u)"
timeout 120 "$GODOT" --headless --path . res://tests/net_test.tscn -- host "$CODE" > build/net_host.log 2>&1 &
HOST=$!
sleep 1
CLIENT_OK=0
timeout 120 "$GODOT" --headless --path . res://tests/net_test.tscn -- client "$CODE" > build/net_client.log 2>&1 || CLIENT_OK=$?
HOST_OK=0
wait $HOST || HOST_OK=$?
cat build/net_host.log build/net_client.log
rm -f "$CODE"
[ "$CLIENT_OK" = 0 ] && [ "$HOST_OK" = 0 ] || { echo "::error::multiplayer test failed"; exit 1; }
if grep -E "SCRIPT ERROR" build/net_host.log build/net_client.log; then
  echo "::error::script errors during multiplayer test"; exit 1
fi
echo "All tests passed."
