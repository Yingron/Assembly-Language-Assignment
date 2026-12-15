@echo off
pushd "%~dp0" || exit /b 1
"%WINDIR%\Microsoft.NET\Framework\v4.0.30319\csc.exe" /nologo /codepage:65001 /optimize+ /target:winexe /out:STUDIO.EXE STUDIO.CS
popd
