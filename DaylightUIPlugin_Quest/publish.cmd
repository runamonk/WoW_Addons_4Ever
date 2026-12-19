@echo off
setlocal
set "DEST=C:\Games\World of Warcraft\_forever_\Interface\AddOns\DaylightUIPlugin_Quest"
robocopy "%~dp0." "%DEST%" *.lua *.xml *.toc /NJH /NJS /NP
if errorlevel 8 exit /b 1
robocopy "%~dp0Media" "%DEST%\Media" *.png /NJH /NJS /NP
if errorlevel 8 exit /b 1
exit /b 0
