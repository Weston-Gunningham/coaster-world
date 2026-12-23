#!/bin/sh
# Runs the installed Godot from this folder: ./g.sh <arguments>
exec "${GODOT:-/c/Users/$USERNAME/AppData/Local/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.7.2-stable_win64_console.exe}" "$@"
