; HELLO.COM - sample external program, opened by the magazine.
; Shows a message, waits for a key and returns to MSX-DOS
; (MAG.BAT then reopens the magazine).
; Starts with SCREEN 0, so the text shows whatever the screen mode was.
CALSLT  equ 001Ch
CHGMOD  equ 005Fh
EXPTBL  equ 0FCC1h
        org 0100h
        xor a                   ; SCREEN 0
        ld ix,CHGMOD
        ld iy,(EXPTBL-1)        ; IYH = BIOS slot
        call CALSLT
        ei
        ld de,msg
        ld c,09h                ; _STROUT
        call 0005h
        ld c,08h                ; _INNOE: wait for a key
        call 0005h
        ld c,00h                ; _TERM0
        jp 0005h
msg:    db 12,13,10
        db "  Hello! I am HELLO.COM, an external program.",13,10,13,10
        db "  The magazine quit, MAG.BAT ran me and, when I",13,10
        db "  finish, it opens the magazine again, on the same",13,10
        db "  page you were reading.",13,10,13,10
        db "  Press a key to go back...$"
