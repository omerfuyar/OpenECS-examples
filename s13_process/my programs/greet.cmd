@rem The script greet for Windows, which starts only files with an ending such as .cmd.
@"%~dp0..\..\..\OpenECS.exe" --preset "%~dp0..\preset.lua" --call runner.join %*
