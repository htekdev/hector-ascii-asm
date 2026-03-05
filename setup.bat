@echo off
REM =============================================================================
REM setup.bat — Install NASM and LLVM for building assembly projects
REM =============================================================================
setlocal

echo.
echo ==========================================
echo   Setting up Assembly Build Tools
echo ==========================================
echo.

REM --- Install NASM via winget ---
echo [1/2] Checking for NASM...
where nasm >nul 2>&1
if %ERRORLEVEL% equ 0 (
    echo       NASM is already installed.
    nasm -v
) else (
    echo       Installing NASM via winget...
    winget install NASM.NASM --accept-package-agreements --accept-source-agreements
    if %ERRORLEVEL% neq 0 (
        echo [ERROR] Failed to install NASM. Try manually:
        echo         https://www.nasm.us/pub/nasm/releasebuilds/
        exit /b 1
    )
    echo       NASM installed. You may need to restart your terminal for PATH updates.
)

REM --- Install LLVM via winget ---
echo.
echo [2/2] Checking for LLVM (lld-link)...
where lld-link >nul 2>&1
if %ERRORLEVEL% equ 0 (
    echo       LLVM is already installed.
    lld-link --version
) else (
    echo       Installing LLVM via winget...
    winget install LLVM.LLVM --accept-package-agreements --accept-source-agreements
    if %ERRORLEVEL% neq 0 (
        echo [ERROR] Failed to install LLVM. Try manually:
        echo         https://releases.llvm.org/
        exit /b 1
    )
    echo       LLVM installed. You may need to restart your terminal for PATH updates.
)

echo.
echo ==========================================
echo   Setup complete!
echo ==========================================
echo.
echo   After setup, build with:  build.bat
echo.

endlocal
