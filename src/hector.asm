; =============================================================================
; hector.asm — ASCII Art Animation of "HECTOR"
; x86-64 Windows Console Application (NASM syntax)
;
; Build:  nasm -f win64 src\hector.asm -o hector.obj
;         llvm-dlltool -d kernel32.def -l kernel32.lib -m i386:x86-64
;         lld-link /subsystem:console /entry:main hector.obj kernel32.lib
;
; Pure Windows API — no C runtime dependency.
; =============================================================================

bits 64
default rel

; ---------------------------------------------------------------------------
; Windows API imports (kernel32.dll)
; ---------------------------------------------------------------------------
extern GetStdHandle
extern WriteConsoleA
extern SetConsoleCursorPosition
extern SetConsoleTextAttribute
extern FillConsoleOutputCharacterA
extern FillConsoleOutputAttribute
extern GetConsoleScreenBufferInfo
extern Sleep
extern ExitProcess

; ---------------------------------------------------------------------------
; Constants
; ---------------------------------------------------------------------------
STD_OUTPUT_HANDLE   equ -11

; Console foreground colors
FG_BLACK            equ 0x00
FG_BLUE             equ 0x01
FG_GREEN            equ 0x02
FG_CYAN             equ 0x03
FG_RED              equ 0x04
FG_MAGENTA          equ 0x05
FG_YELLOW           equ 0x06
FG_WHITE            equ 0x07
FG_INTENSE          equ 0x08

; Layout
LETTER_HEIGHT       equ 7
LETTER_WIDTH        equ 9
NUM_LETTERS         equ 6
TOP_MARGIN          equ 3
LEFT_MARGIN         equ 2

; Timing (ms)
LINE_DELAY          equ 40
LETTER_DELAY        equ 120
FINAL_PAUSE         equ 300
COLOR_SWEEP_DELAY   equ 80
END_PAUSE           equ 2000

; Line stride: each line is 8 visible chars + null = 9 bytes
LINE_STRIDE         equ 9
LINE_CHARS          equ 8

; ---------------------------------------------------------------------------
; Data
; ---------------------------------------------------------------------------
section .data

letter_H:
    db "##    ##", 0
    db "##    ##", 0
    db "##    ##", 0
    db "########", 0
    db "##    ##", 0
    db "##    ##", 0
    db "##    ##", 0

letter_E:
    db "########", 0
    db "##      ", 0
    db "##      ", 0
    db "######  ", 0
    db "##      ", 0
    db "##      ", 0
    db "########", 0

letter_C:
    db " ###### ", 0
    db "##    ##", 0
    db "##      ", 0
    db "##      ", 0
    db "##      ", 0
    db "##    ##", 0
    db " ###### ", 0

letter_T:
    db "########", 0
    db "   ##   ", 0
    db "   ##   ", 0
    db "   ##   ", 0
    db "   ##   ", 0
    db "   ##   ", 0
    db "   ##   ", 0

letter_O:
    db " ###### ", 0
    db "##    ##", 0
    db "##    ##", 0
    db "##    ##", 0
    db "##    ##", 0
    db "##    ##", 0
    db " ###### ", 0

letter_R:
    db "######  ", 0
    db "##    ##", 0
    db "##    ##", 0
    db "######  ", 0
    db "##  ##  ", 0
    db "##   ## ", 0
    db "##    ##", 0

letter_table:
    dq letter_H
    dq letter_E
    dq letter_C
    dq letter_T
    dq letter_O
    dq letter_R

subtitle:
    db "  << Assembled with love in x86-64 >>", 0
subtitle_len equ $ - subtitle - 1

color_sequence:
    dw FG_RED    | FG_INTENSE
    dw FG_YELLOW | FG_INTENSE
    dw FG_GREEN  | FG_INTENSE
    dw FG_CYAN   | FG_INTENSE
    dw FG_BLUE   | FG_INTENSE
    dw FG_MAGENTA| FG_INTENSE
NUM_COLORS equ 6

; ---------------------------------------------------------------------------
; BSS
; ---------------------------------------------------------------------------
section .bss
    hConsole    resq 1
    written     resd 1
    csbi        resb 22

; ---------------------------------------------------------------------------
; Code
; ---------------------------------------------------------------------------
section .text
global main

; =====================================================================
; pack_coord — packs X (low word) and Y (high word) into EAX
;   Input:  ECX = X, EDX = Y
;   Output: EAX = COORD packed as DWORD
; =====================================================================
pack_coord:
    mov     eax, edx
    shl     eax, 16
    or      eax, ecx
    ret

; =====================================================================
; set_cursor — sets console cursor position
;   Input:  ECX = X, EDX = Y
;   Uses shadow space at [rsp] (caller must have allocated frame)
; =====================================================================
set_cursor:
    push    rbx
    sub     rsp, 32                 ; shadow space (aligned: push=8+sub32=40, 40 mod 16 = 8... but caller's CALL pushed 8, so total = 48, 48 mod 16 = 0 ✓)

    ; Pack COORD
    mov     eax, edx
    shl     eax, 16
    or      eax, ecx
    mov     edx, eax                ; COORD in edx (2nd param, passed by value)
    mov     rcx, [rel hConsole]     ; 1st param: handle
    call    SetConsoleCursorPosition

    add     rsp, 32
    pop     rbx
    ret

; =====================================================================
; write_str — writes a string to console at current cursor
;   Input:  RCX = pointer to string, EDX = length
; =====================================================================
write_str:
    push    rbx
    push    rsi
    sub     rsp, 48                 ; shadow (32) + 5th param (8) + align (8)

    mov     rsi, rcx                ; save string ptr
    mov     ebx, edx                ; save length

    mov     rcx, [rel hConsole]
    mov     rdx, rsi
    mov     r8d, ebx
    lea     r9, [rel written]
    mov     qword [rsp+32], 0       ; lpReserved = NULL
    call    WriteConsoleA

    add     rsp, 48
    pop     rsi
    pop     rbx
    ret

; =====================================================================
; set_color — sets console text attribute
;   Input:  ECX = color attribute
; =====================================================================
set_color:
    push    rbx
    sub     rsp, 32

    mov     edx, ecx                ; attribute (2nd param)
    mov     rcx, [rel hConsole]     ; handle (1st param)
    call    SetConsoleTextAttribute

    add     rsp, 32
    pop     rbx
    ret

; =====================================================================
; sleep_ms — sleeps for specified milliseconds
;   Input:  ECX = milliseconds
; =====================================================================
sleep_ms:
    push    rbx
    sub     rsp, 32
    call    Sleep
    add     rsp, 32
    pop     rbx
    ret

; =====================================================================
; draw_letter — draws one letter at position with animation
;   Input:  R12 = letter index (0-5)
;   Clobbers: R13, R14, RSI (all callee-saved, saved by caller)
; =====================================================================
draw_letter:
    push    rbx
    push    r13
    push    r14
    push    rsi
    sub     rsp, 8                  ; align: 4 pushes (32) + sub 8 = 40 + ret addr 8 = 48, 48 mod 16 = 0 ✓

    ; Get letter data pointer
    lea     rax, [rel letter_table]
    mov     rsi, [rax + r12 * 8]

    ; Calculate X position
    mov     eax, r12d
    imul    eax, LETTER_WIDTH
    add     eax, LEFT_MARGIN
    mov     r14d, eax               ; r14 = X

    xor     r13d, r13d              ; r13 = line index

.draw_line:
    cmp     r13d, LETTER_HEIGHT
    jge     .draw_done

    ; Set cursor
    mov     ecx, r14d               ; X
    lea     edx, [r13d + TOP_MARGIN] ; Y
    call    set_cursor

    ; Write line
    mov     eax, r13d
    imul    eax, LINE_STRIDE
    lea     rcx, [rsi + rax]        ; string pointer
    mov     edx, LINE_CHARS         ; length
    call    write_str

    ; Delay
    mov     ecx, LINE_DELAY
    call    sleep_ms

    inc     r13d
    jmp     .draw_line

.draw_done:
    add     rsp, 8
    pop     rsi
    pop     r14
    pop     r13
    pop     rbx
    ret

; =====================================================================
; redraw_letter — redraws a letter without animation delay
;   Input:  R12 = letter index
; =====================================================================
redraw_letter:
    push    rbx
    push    r13
    push    r14
    push    rsi
    sub     rsp, 8

    lea     rax, [rel letter_table]
    mov     rsi, [rax + r12 * 8]

    mov     eax, r12d
    imul    eax, LETTER_WIDTH
    add     eax, LEFT_MARGIN
    mov     r14d, eax

    xor     r13d, r13d

.redraw_line:
    cmp     r13d, LETTER_HEIGHT
    jge     .redraw_done

    mov     ecx, r14d
    lea     edx, [r13d + TOP_MARGIN]
    call    set_cursor

    mov     eax, r13d
    imul    eax, LINE_STRIDE
    lea     rcx, [rsi + rax]
    mov     edx, LINE_CHARS
    call    write_str

    inc     r13d
    jmp     .redraw_line

.redraw_done:
    add     rsp, 8
    pop     rsi
    pop     r14
    pop     r13
    pop     rbx
    ret

; =====================================================================
; clear_screen — fills console with spaces and resets cursor
; =====================================================================
clear_screen:
    push    rbx
    push    r12
    sub     rsp, 48                 ; shadow (32) + 5th param (8) + align (8)

    ; Get screen buffer info
    mov     rcx, [rel hConsole]
    lea     rdx, [rel csbi]
    call    GetConsoleScreenBufferInfo

    ; Total cells = dwSize.X * dwSize.Y
    lea     rax, [rel csbi]
    movzx   ecx, word [rax]         ; X
    movzx   edx, word [rax + 2]     ; Y
    imul    ecx, edx
    mov     r12d, ecx               ; save total

    ; Fill with spaces
    mov     rcx, [rel hConsole]
    mov     edx, 0x20               ; space
    mov     r8d, r12d               ; count
    xor     r9d, r9d                ; coord {0,0}
    lea     rax, [rel written]
    mov     [rsp+32], rax           ; 5th param
    call    FillConsoleOutputCharacterA

    ; Fill attributes
    mov     rcx, [rel hConsole]
    mov     edx, FG_WHITE
    mov     r8d, r12d
    xor     r9d, r9d
    lea     rax, [rel written]
    mov     [rsp+32], rax
    call    FillConsoleOutputAttribute

    ; Reset cursor to origin
    mov     ecx, 0
    mov     edx, 0
    call    set_cursor

    add     rsp, 48
    pop     r12
    pop     rbx
    ret

; =====================================================================
; main — Entry point
; =====================================================================
main:
    push    rbp
    mov     rbp, rsp
    push    r12
    push    r13
    push    r14
    push    r15
    push    rbx
    push    rsi
    push    rdi
    sub     rsp, 8                  ; 7 pushes + rbp = 64 bytes, +8 = 72
                                    ; return addr (8) + 72 = 80, 80 mod 16 = 0 ✓

    ; --- Get console handle ---
    mov     ecx, STD_OUTPUT_HANDLE
    sub     rsp, 32
    call    GetStdHandle
    add     rsp, 32
    mov     [rel hConsole], rax

    ; --- Clear screen ---
    call    clear_screen

    ; --- Set initial color: bright green ---
    mov     ecx, FG_GREEN | FG_INTENSE
    call    set_color

    ; --- Animate each letter ---
    xor     r12d, r12d

.letter_loop:
    cmp     r12d, NUM_LETTERS
    jge     .letters_done

    call    draw_letter

    mov     ecx, LETTER_DELAY
    call    sleep_ms

    inc     r12d
    jmp     .letter_loop

.letters_done:
    ; --- Pause ---
    mov     ecx, FINAL_PAUSE
    call    sleep_ms

    ; --- Color sweep: 3 passes ---
    xor     r15d, r15d              ; pass counter

.sweep_pass:
    cmp     r15d, 3
    jge     .sweep_done

    xor     r12d, r12d              ; letter index

.sweep_letter:
    cmp     r12d, NUM_LETTERS
    jge     .sweep_next_pass

    ; Pick color: (letter + pass) % NUM_COLORS
    mov     eax, r12d
    add     eax, r15d
    xor     edx, edx
    mov     ecx, NUM_COLORS
    div     ecx
    lea     rax, [rel color_sequence]
    movzx   ecx, word [rax + rdx * 2]
    call    set_color

    call    redraw_letter

    mov     ecx, COLOR_SWEEP_DELAY
    call    sleep_ms

    inc     r12d
    jmp     .sweep_letter

.sweep_next_pass:
    inc     r15d
    jmp     .sweep_pass

.sweep_done:
    ; --- Final color: bright white ---
    mov     ecx, FG_WHITE | FG_INTENSE
    call    set_color

    xor     r12d, r12d
.final_loop:
    cmp     r12d, NUM_LETTERS
    jge     .final_done
    call    redraw_letter
    inc     r12d
    jmp     .final_loop

.final_done:
    ; --- Print subtitle ---
    mov     ecx, FG_CYAN
    call    set_color

    ; Position: Y = TOP_MARGIN + LETTER_HEIGHT + 2 = 12, X = 4
    mov     ecx, 4
    mov     edx, TOP_MARGIN + LETTER_HEIGHT + 2
    call    set_cursor

    lea     rcx, [rel subtitle]
    mov     edx, subtitle_len
    call    write_str

    ; Move cursor below subtitle
    mov     ecx, 0
    mov     edx, TOP_MARGIN + LETTER_HEIGHT + 4
    call    set_cursor

    ; Reset to default color
    mov     ecx, FG_WHITE
    call    set_color

    ; --- Final pause ---
    mov     ecx, END_PAUSE
    call    sleep_ms

    ; --- Clean exit ---
    add     rsp, 8
    pop     rdi
    pop     rsi
    pop     rbx
    pop     r15
    pop     r14
    pop     r13
    pop     r12
    pop     rbp

    xor     ecx, ecx
    sub     rsp, 32
    call    ExitProcess
