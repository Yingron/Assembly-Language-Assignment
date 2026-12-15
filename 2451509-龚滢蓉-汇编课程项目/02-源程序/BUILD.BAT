@echo off
masm PULSE.ASM,PULSE.OBJ,PULSE.LST;
if errorlevel 1 goto failed
link PULSE.OBJ,PULSE.EXE,PULSE.MAP;
if errorlevel 2 goto failed
PULSE.EXE
if errorlevel 1 goto failed
echo PULSE.COM is ready.
goto done
:failed
echo Build failed. Check the assembler and linker messages.
:done
