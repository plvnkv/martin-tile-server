@echo off
setlocal
pushd "%~dp0" || exit /b 1

".\martin.exe" --config "martin.yaml"
set "martin_exit=%errorlevel%"

popd
if not "%martin_exit%"=="0" pause
exit /b %martin_exit%