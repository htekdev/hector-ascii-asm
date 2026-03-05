# HECTOR — ASCII Art Animation in x86-64 Assembly

A Windows console application written in pure **x86-64 assembly** (NASM syntax) that displays an animated ASCII art rendering of the name **HECTOR**.

```
##    ## ########  ######  ######## ##    ## ######
##    ## ##       ##    ##    ##    ##    ## ##    ##
##    ## ##       ##          ##    ##    ## ##    ##
######## ######   ##          ##    ##    ## ######
##    ## ##       ##          ##    ##    ## ##  ##
##    ## ##       ##    ##    ##    ##    ## ##   ##
##    ## ########  ######     ##     ######  ##    ##

  << Assembled with love in x86-64 >>
```

## Features

- **Pure assembly** — no C runtime, no external libraries, only Windows API calls
- **Animated reveal** — letters build line-by-line from top to bottom, left to right
- **Color sweep** — after the name appears, a rainbow color sweep animates across the letters
- **Clean exit** — resets console colors and cursor position before exiting

## Prerequisites

| Tool | Purpose | Install |
|------|---------|---------|
| [NASM](https://www.nasm.us/) | Assembler | `winget install NASM.NASM` |
| [LLVM](https://llvm.org/) | Linker (lld-link) + dlltool | `winget install LLVM.LLVM` |

> **Note**: This is an x86-64 application. On ARM64 Windows 11, it runs seamlessly via the built-in x86-64 emulation layer.

## Quick Start

```bash
# 1. Install tools (or run setup.bat)
winget install NASM.NASM
winget install LLVM.LLVM

# 2. Build
build.bat

# 3. Run
hector.exe
```

## Build Details

The build process has three steps:

1. **Assemble**: NASM compiles `src/hector.asm` into a Win64 object file
   ```
   nasm -f win64 src/hector.asm -o hector.obj
   ```

2. **Generate import library**: llvm-dlltool creates a kernel32.lib from the .def file
   ```
   llvm-dlltool -d kernel32.def -l kernel32.lib -m i386:x86-64
   ```

3. **Link**: lld-link produces a Windows console executable
   ```
   lld-link /subsystem:console /entry:main hector.obj kernel32.lib /out:hector.exe
   ```

## Project Structure

```
hector-ascii-asm/
├── src/
│   └── hector.asm      # Main assembly source (~400 lines)
├── build.bat           # One-click build script
├── setup.bat           # Tool installation helper
├── kernel32.def        # Import definitions for kernel32.dll
├── tools/              # Local tool storage (gitignored)
├── .github/
│   └── workflows/
│       └── build.yml   # CI: validates assembly compiles
├── .gitignore
└── README.md
```

## How It Works

The program uses the following Windows API functions from `kernel32.dll`:

| Function | Purpose |
|----------|---------|
| `GetStdHandle` | Get console output handle |
| `WriteConsoleA` | Write text to console |
| `SetConsoleCursorPosition` | Position cursor for each line of art |
| `SetConsoleTextAttribute` | Change text color for effects |
| `FillConsoleOutputCharacterA` | Clear screen |
| `Sleep` | Animation timing |
| `ExitProcess` | Clean exit |

All API calls follow the **Windows x64 calling convention** (RCX, RDX, R8, R9 for parameters; 32-byte shadow space).

## Architecture

- **Target**: x86-64 (PE64 Windows Console)
- **Assembler**: NASM (Netwide Assembler)
- **Linker**: lld-link (LLVM)
- **Dependencies**: `kernel32.dll` only (present on all Windows systems)

## License

MIT
