#!/bin/zsh
set -eu
cd "$(dirname "$0")/.."
sdk="$(cat "$HOME/Library/Application Support/Garmin/ConnectIQ/current-sdk.cfg")"
mkdir -p bin
echo "Create a key at https://connect.garmin.com/app/settings/personalApiToken"
echo "Paste it below and press Return. The key stays hidden."
java -cp "$sdk/bin/monkeybrains.jar" tools/HrvSettings.java
