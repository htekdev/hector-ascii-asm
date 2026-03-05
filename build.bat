@echo off
REM =============================================================================
REM build.bat — Assemble and link hector.asm into hector.exe
REM
REM Toolchain: NASM (assembler) + lld-link (LLVM linker)
REM =============================================================================
setlocal

echo.
echo ==========================================
echo   Building HECTOR ASCII Art Animation
echo ==========================================
echo.

REM Check for NASM
where nasm >nul 2>&1
if %ERRORLEVEL% neq 0 (
    echo [ERROR] NASM not found. Run setup.bat first or install NASM:
    echo         winget install NASM.NASM
    exit /b 1
)

REM Check for lld-link (LLVM linker)
where lld-link >nul 2>&1
if %ERRORLEVEL% neq 0 (
    REM Try common LLVM install path
    if exist "C:\Program Files\LLVM\bin\lld-link.exe" (
        set "PATH=C:\Program Files\LLVM\bin;%PATH%"
    ) else (
        echo [ERROR] lld-link not found. Install LLVM:
        echo         winget install LLVM.LLVM
        exit /b 1
    )
)

REM Check for llvm-dlltool
where llvm-dlltool >nul 2>&1
if %ERRORLEVEL% neq 0 (
    if exist "C:\Program Files\LLVM\bin\llvm-dlltool.exe" (
        set "PATH=C:\Program Files\LLVM\bin;%PATH%"
    ) else (
        echo [ERROR] llvm-dlltool not found. Install LLVM:
        echo         winget install LLVM.LLVM
        exit /b 1
    )
)

echo [1/3] Assembling src\hector.asm ...
nasm -f win64 src\hector.asm -o hector.obj
if %ERRORLEVEL% neq 0 (
    echo [ERROR] Assembly failed!
    exit /b 1
)
echo       OK

echo [2/3] Generating kernel32 import library ...
if not exist kernel32.lib (
    llvm-dlltool -d kernel32.def -l kernel32.lib -m i386:x86-64
    if %ERRORLEVEL% neq 0 (
        echo [ERROR] Import library generation failed!
        exit /b 1
    )
)
echo       OK

echo [3/3] Linking hector.obj ...
lld-link /subsystem:console /entry:main hector.obj kernel32.lib /out:hector.exe
if %ERRORLEVEL% neq 0 (
    echo [ERROR] Linking failed!
    exit /b 1
)
echo       OK

echo.
echo ==========================================
echo   Build complete: hector.exe (x86-64)
echo ==========================================
echo.
echo   Run with:  hector.exe
echo.

endlocal
