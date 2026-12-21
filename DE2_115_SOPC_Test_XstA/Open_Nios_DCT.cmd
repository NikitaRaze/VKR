@echo off
setlocal
set "SOPC_KIT_NIOS2=C:\altera\11.0sp1\nios2eds"
set "QUARTUS_ROOTDIR=C:\altera\11.0sp1\quartus"
set "NIOS_IDE=%SOPC_KIT_NIOS2%\bin\eclipse-nios2.exe"
set "PATH=%SOPC_KIT_NIOS2%\bin\gnu\H-i686-mingw32\bin;%QUARTUS_ROOTDIR%\bin\cygwin\bin;%SOPC_KIT_NIOS2%\bin;%SOPC_KIT_NIOS2%\sdk2\bin;%QUARTUS_ROOTDIR%\bin;%PATH%"
set "WS=%~dp0software"
if not exist "%NIOS_IDE%" (
    echo Nios II 11.0 SP1 not found at "%NIOS_IDE%"
    pause
    exit /b 1
)
if not exist "%WS%\NiosSystem\dct_test.c" (
    echo Cannot find "%WS%\NiosSystem\dct_test.c"
    pause
    exit /b 1
)
if /i "%~1"=="build" (
    make -C "%WS%\NiosSystem_bsp" all || exit /b 1
    make -C "%WS%\NiosSystem" all || exit /b 1
    exit /b 0
)
start "" "%NIOS_IDE%" -data "%WS%" -refresh --launcher.openFile "%WS%\NiosSystem\dct_test.c"
