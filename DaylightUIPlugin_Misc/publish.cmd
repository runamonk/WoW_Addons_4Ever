@echo off
setlocal

set "SRC=%~dp0."
set "DEST=C:\Games\World of Warcraft\_forever_\Interface\AddOns\DaylightUIPlugin_Misc"

rem Mirror the addon folder, skipping this script.
robocopy "%SRC%" "%DEST%" /MIR /XF publish.cmd /NJH /NJS /NP

rem Robocopy exit codes below 8 mean success.
if %ERRORLEVEL% GEQ 8 (
    echo Publish failed.
    exit /b 1
)

echo Published to %DEST%
exit /b 0
