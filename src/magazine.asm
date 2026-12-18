;=====================================================================
;  MAGAZINE.COM  -  Digital Magazine for MSX2+ / MSX-DOS 2
;
;  Assemble with:  pasmo magazine.asm MAGAZINE.COM
;  MSX2 / MSX-DOS 1 / 64 KB RAM / 128 KB VRAM version:
;                pasmo --equ DOS1=1 magazine.asm MAGAZINE.COM
;     - files through FCBs (disk root only: folders are ignored)
;     - 32 KB cache in RAM pages 1 and 2 (no Memory Mapper)
;     - external programs: RETURN.BAT + MAGPOS.DAT (no environment
;       variables); SCREEN 8 cover (COVER.SC8) on the V9938
;  Run:          A>MAGAZINE       (AUTOEXEC.BAT already does it)
;
;  Screens used
;   - Cover ...... SCREEN 12  (256x212, YJK, 19,268 colors) - MSX2+ only
;   - Menu/texts   SCREEN 7   (512x212, 16 colors out of 512) - highest
;                  VDP resolution; allows 2 columns of 40 characters
;
;  Cache (for faster pages)
;   1. Files: up to 192 KB of mapped memory (Memory Mapper, allocated
;      by MSX-DOS 2) hold cover, menu, articles and images. Each
;      file is read from the disk only once; after that it comes from RAM.
;   2. Video: SCREEN 7 has 2 VRAM pages. A page is always
;      drawn on the hidden page and shown all at once; while the
;      reader reads, the NEXT page is already drawn on the hidden page.
;      Pressing a key interrupts this pre-drawing.
;
;  Files on the disk (same directory as the program)
;   COVER.SCC  SCREEN 12 cover (BSAVE or raw, 54,272 bytes)
;   MENU.TXT   list of articles (UTF-8, CP1252 or ASCII)
;   *.TXT      articles (UTF-8, CP1252 or ASCII)
;   *.IMG      16-color images in the magazine format (see tools/)
;
;  Commands inside articles (at the start of a line)
;   @TIT text       title / highlighted subheading
;   @IMG FILE.IMG   inserts an image in the middle of the text
;   @COL            jumps to the next column
;   @PAG            jumps to the next page
;   @@text          line that starts with '@' (shows "@text")
;   @...            anything else starting with @ = comment
;=====================================================================

        if defined DOS1
V_DOS1  equ 1
        else
V_DOS1  equ 0
        endif

; ----- MSX-DOS entry points in page 0 ------------------------------
BDOS    equ 0005h
RDSLT   equ 000Ch
CALSLT  equ 001Ch

; ----- BIOS (called through CALSLT) --------------------------------
DISSCR  equ 0041h
ENASCR  equ 0044h
CHGMOD  equ 005Fh
CHGET   equ 009Fh
BREAKX  equ 00B7h               ; (CTRL+STOP) - marks waiting for a key
GTSTCK  equ 00D5h               ; joystick: direction
GTTRIG  equ 00D8h               ; joystick: buttons
KILBUF  equ 0156h
INIPLT  equ 0141h               ; SUB-ROM: default palette

; ----- system variables -------------------------------------------
RG2SAV  equ 0F3E1h
RG7SAV  equ 0F3E6h
PUTPNT  equ 0F3F8h              ; keyboard queue
GETPNT  equ 0F3FAh
CGPNT   equ 0F91Fh              ; slot + address of the font in ROM
EXBRSA  equ 0FAF8h              ; SUB-ROM slot
HOKVLD  equ 0FB20h
MODE    equ 0FAFCh              ; bits 1-2: VRAM (10b = 128 KB)
JIFFY   equ 0FC9Eh              ; counts video frames (1/60 s)
DISKVE  equ 0F323h              ; DOS 1: -> address of the disk error routine
BREAKV  equ 0F325h              ; DOS 1: -> address of the CTRL+C/abort routine
EXPTBL  equ 0FCC1h              ; BIOS slot
EXTBIO  equ 0FFCAh
RG8SAV  equ 0FFE7h
RG9SAV  equ 0FFE8h
RG25SAV equ 0FFFAh

; ----- MSX-DOS 2 functions ----------------------------------------
D_TERM0 equ 00h
D_STROUT equ 09h
D_OPEN  equ 43h
D_CLOSE equ 45h
D_READ  equ 48h
D_SEEK  equ 4Ah
D_TERM  equ 62h
D_DEFAB equ 63h
D_DOSVER equ 6Fh
D_CREATE equ 44h
D_WRITE equ 49h
D_DEFER equ 64h                 ; disk error routine
D_GENV  equ 6Bh                 ; reads an environment variable
D_SENV  equ 6Ch                 ; sets an environment variable

; ----- MSX-DOS 1 functions (FCB) ------------------------------------
F_OPEN  equ 0Fh
F_CLOSE equ 10h
F_DEL   equ 13h
F_MAKE  equ 16h
F_DTA   equ 1Ah
F_WRBLK equ 26h
F_RDBLK equ 27h
NFCB    equ 3                   ; files open at the same time
FCBSZ   equ 37

; ----- cache --------------------------------------------------------
MAXSEG  equ 12                  ; 16 KB segments (192 KB)
MAXCE   equ 24                  ; files in the cache
CE_SIZE equ 19                  ; name(13) start(3) size(2) folder(1)

; ----- "open file" object (pointed to by IX) ------------------------
O_TYPE  equ 0                   ; 0 closed, 1 disk, 2 cache
O_HAND  equ 1                   ; DOS handle
O_POS   equ 2                   ; position (16 bits)
O_LEN   equ 4                   ; size (cache)
O_START   equ 6                   ; start in the cache (24 bits)
O_SIZE  equ 9

; ----- text screen layout (SCREEN 7) ------------------------------
LINEH   equ 11                  ; line height (6x11 cell)
TOP     equ 16                  ; first text line
MAXY    equ 189                 ; last valid Y position for a line
IMGBOT  equ 200                 ; lower limit for images
COL0X   equ 10
COL1X   equ 262
COLW2   equ 240                 ; 40 characters per column (2 columns)
COLW1   equ 492                 ; 82 characters (1 column)
MAXVIS  equ 13                  ; contents items kept (visible window)
MAXART  equ 255                 ; items in MENU.TXT (more than fit
                                ; in the root directory of a 720 KB disk)
MAXPG   equ 200                 ; pages per article
ITEMY   equ 38

; ----- colors (indexes into the magazine palette) -----------------
C_BLACK equ 0
C_WHITE equ 1
C_PAPER equ 2
C_DGRAY equ 3
C_GRAY  equ 4
C_RED   equ 6
C_DRED  equ 7
C_BLUE  equ 8
C_NAVY  equ 9

; ----- color elements (@COR in MENU.TXT): ink/background pair -----
E_TEXT equ 0
E_TITLE   equ 1
E_HEAD   equ 2
E_FOOT   equ 3
E_MENU  equ 4
E_SEL   equ 5
E_INDEX   equ 6
E_WARN equ 7
E_CODE   equ 8                   ; code blocks (@CODIGO ... @FIM)
E_BTN   equ 9                   ; program buttons (@BOTAO)
E_SUM   equ 10                  ; summary window of the contents (@SUMMARY)
NCOLEL  equ 11
INHERIT   equ 0FFh                ; background = the same as TEXT
MAXMIMG equ 4                   ; pictures on the menu
MIMGSZ  equ 17                  ; name(13) + x(2) + y(1) + folder(1)
MAXBTN  equ 4                   ; buttons per page
BTSZ    equ 19                  ; name(13) x(2) y(1) text position(2) folder(1)
MAXLNK  equ 4                   ; levels of links between articles (@LINK)
MAXMTXT equ 5                   ; free texts on the menu (@TEXT)
MTXSZ   equ 64                  ; x(2) y(1) text(61)
IBUFSZ  equ 512                 ; read buffer for images
MAXDIR  equ 12                  ; different folders (0 is the magazine's)
DIRLEN  equ 24                  ; path of a folder (23 characters + 0)
PTHMAX  equ 32                  ; path written in a TXT file
HIRAM   equ 0C000h              ; tables in page 3 (below the stack)

; ----- keys -------------------------------------------------------
K_ENTER equ 0Dh
K_ESC   equ 1Bh
K_RIGHT equ 1Ch
K_LEFT  equ 1Dh
K_UP    equ 1Eh
K_DOWN  equ 1Fh
REPINI  equ 24                  ; joystick: 1st repeat (frames)
REPRAP  equ 6                   ; and the following ones

        org 0100h

;=====================================================================
;  MAIN PROGRAM
;=====================================================================
start:
        ; The stack stays where MSX-DOS put it (top of the TPA, page 3).
        ; It must NOT be in page 1: the disk ROM / DOS 2 kernel
        ; is switched into that page on interrupts (H.TIMI), in the BDOS and in
        ; EXTBIO, and the stack would vanish under it.
        if V_DOS1 = 0
        ld b,0
        ld c,D_DOSVER
        call BDOS
        or a
        jr nz,nodos2
        ld a,b
        cp 2
        jr nc,dos2ok
nodos2: ld de,s_nodos2
        ld c,D_STROUT
        call BDOS
        ld c,D_TERM0
        jp BDOS
        endif
dos2ok:
        ld hl,0                 ; the stack (top of the TPA) must be
        add hl,sp               ; above the page 3 tables
        ld de,hiend+512
        or a
        sbc hl,de
        jr nc,tpaok
        ld de,s_notpa
        ld c,D_STROUT
        call BDOS
        ld c,D_TERM0
        jp BDOS
tpaok:
        ld (stk0),sp            ; initial stack (to abort / recover)
        xor a
        ld (bmon),a             ; no bookmark until MENU.TXT asks
        ld (bmlast),a
        ld (wflag),a
        if V_DOS1
        ld hl,fcbuse            ; fcbuse, dosa: clear
        ld b,NFCB+1
        xor a
tp_z:   ld (hl),a
        inc hl
        djnz tp_z
        ld (vflag),a
        ld (wflag),a
        endif
        call chkhw               ; MSX2 with 128 KB of VRAM?
        ld hl,VPARK             ; texts in the 3 languages -> VRAM, before
        ld a,40h                ; the work area overwrites them
        call vrpark
        ld hl,lt_en
        ld bc,lt_end-lt_en
        call vout
        xor a
        ld (joyant),a
        ld (lnkdep),a           ; no link history
        ld (lang),a             ; English, if MENU.TXT has no @LANG
        ld de,s_loading
        ld c,D_STROUT
        call dos
        ld a,0FFh               ; color table not built yet
        ld (expcor),a
        ld de,abortrt           ; CTRL+STOP / error: restore the screen
        ld c,D_DEFAB
        call dos
        if V_DOS1 = 0
        ld de,dskerr2           ; disk errors while writing the bookmark
        ld c,D_DEFER
        call dos
        endif
        call mapinit
        call mkfont
        ld a,1                  ; folder 0 = the magazine's ("")
        ld (ndir),a
        xor a
        ld (dirtab),a
        ld hl,theme              ; save the default theme
        ld de,themedef
        ld bc,THEMESZ
        ldir
        call loadmenu
        jp c,nomenu
        call setlang
        xor a
        ld (resflag),a
        call resume             ; coming back from an external program?
        jr nc,bm_try
        ld (sel),a
        ld a,1                  ; ESC on the menu still goes to the cover
        ld (hascover),a
        call ensvis
        ld a,(respg)
        inc a
        jr z,menu               ; program opened from the menu
reopen: call scr7               ; button in an article: reopen the page
        ld a,1
        ld (resflag),a
        ld a,(sel)
        call article
bm_back:
        call menutheme
        jr menu
bm_try: call bmload             ; bookmark (@MARCADOR): Carry + A = article
        jr nc,cover
        ld (sel),a
        call ensvis
        ld a,(sel)              ; same file in MENU.TXT? (it may have changed)
        call entabs
        ld de,envbuf+30
        call streq
        jr nz,cover
        call showcover          ; the cover, then the marked page
        jr c,reopen
        call b_kilbuf
        call b_chget
        cp K_ESC
        jp z,quit
        jr reopen
cover:
        call showcover
        jr c,menu               ; no cover: straight to the menu
        call b_kilbuf
        call b_chget
        cp K_ESC
        jp z,quit
menu:
        call scr7
        call drawmenu
menukey:
        call b_chget
        cp K_UP
        jr z,m_up
        cp K_DOWN
        jr z,m_down
        cp K_ESC
        jr z,m_esc
        cp K_ENTER
        jr z,m_go
        cp ' '
        jr z,m_go
        cp K_RIGHT
        jr z,m_go
        jr menukey
m_esc:  ld a,(hascover)
        or a
        jr nz,cover
        jp quit
m_up:   ld a,(sel)
        or a
        jr z,menukey
        push af
        call unselect
        pop af
        dec a
        jr m_set
m_down: ld a,(nent)
        ld b,a
        ld a,(sel)
        inc a
        cp b
        jr nc,menukey
        push af
        call unselect
        pop af
m_set:  ld (sel),a
        call ensvis             ; left the window? scroll the list
        jr c,m_scr
        ld a,(sel)
        call drawitem
        jr m_sum
m_scr:  call drawlist           ; (clears the list area: texts again)
        call drawmtxt
m_sum:  call drawsum
        jp menukey
m_go:   ld a,(nent)
        or a
        jr z,menukey
        ld a,(sel)
        call entabs
        push hl
        call isprog
        pop hl
        jr nz,m_art
        ld a,(sel)              ; program: .COM .BAT .BAS
        ld (resart),a
        ld a,0FFh
        ld (respg),a
        xor a
        ld (resoff),a
        ld (resoff+1),a
        ld (rescm),a
        push hl                 ; folder of the program
        ld de,15
        add hl,de
        ld a,(hl)
        ld (odir),a
        pop hl
        call runprog            ; only returns if it could not run it
        call drawmenu
        jp menukey
m_art:  ld a,(sel)
        call article
        call menutheme
        call drawmenu
        jp menukey

unselect:                       ; redraw the current item without highlight
        ld a,(sel)
        push af
        ld a,0FFh
        ld (sel),a
        pop af
        push af
        call drawitem
        pop af
        ld (sel),a
        ret

nomenu:                         ; MENU.TXT not found
        call scr7
        call cls
        ld hl,40
        ld (cur_x),hl
        ld a,90
        ld (cur_y),a
        ld a,E_WARN
        call usecolor
        ld hl,s_nomenu
        call drawstr
        call b_kilbuf
        call b_chget
quit:
        if V_DOS1
        ld de,fn_return          ; normal exit: if RETURN.BAT has anything
        ld a,1                  ; (from any previous run), empty it:
        ld c,D_OPEN             ; otherwise MAG.BAT would run it and the magazine
        call dos                ; would open again
        or a
        jr nz,q_1
        push bc
        ld a,2                  ; size
        ld hl,0
        ld de,0
        ld c,D_SEEK
        call dos
        pop bc
        push hl
        ld c,D_CLOSE
        call dos
        pop hl
        ld a,h
        or l
        call nz,clrreturn
q_1:
        else
        ld hl,s_magbat          ; normal exit: MAG.BAT does not repeat
        call q_unset
        ld hl,s_magret        ; and does not call MAG again
        call q_unset
        ld hl,s_magprog
        call q_unset
        endif
doexit:   call restscr
        if V_DOS1
        call rstvec
        else
        ld b,0
        ld c,D_TERM
        call dos
        endif
        ld c,D_TERM0
        jp BDOS

        if V_DOS1 = 0
q_unset:
        ld de,s_empty
        ld c,D_SENV
        jp dos
        endif

        if V_DOS1
breakrt:                        ; DOS 1: abort (disk error/CTRL+C)
        ld sp,(stk0)
        call restscr
        call rstvec
        jp 0
diskerr:                        ; DOS 1: disk error. C = 2 aborts;
        ld a,(wflag)            ; while writing, ignore it (C = 0) and set derr
        or a
        ld a,2
        jr z,de_1
        ld (derr),a
        xor a
de_1:   ld c,a
        ret
pdiskv: dw diskerr
pbreak: dw breakrt
rstvec: ld hl,(odiskv)
        ld (DISKVE),hl
        ld hl,(obreak)
        ld (BREAKV),hl
        ret
        endif

abortrt:                        ; called by DOS before terminating
        if V_DOS1 = 0
        push af
        ld a,(wflag)            ; writing the bookmark: do not quit,
        or a                    ; just stop using the bookmark
        jp nz,ab_wr
        pop af
        endif
        push af
        push bc
        call restscr
        pop bc
        pop af
        ret

restscr:                        ; gives the DOS screen back as it was
        if V_DOS1 = 0
        ld a,(cachok)
        or a
        jr z,rs_1
        ld a,(p2orig)
        call putp2
rs_1:
        endif
        xor a
        call r25
        push hl
        ld hl,INIPLT            ; default palette (SUB-ROM)
        ld (biosad),hl
        pop hl
        push ix
        push iy
        ld ix,(biosad)
        ld iy,(EXBRSA-1)
        call CALSLT
        ei
        pop iy
        pop ix
        xor a                   ; SCREEN 0 (width from MODE/WIDTH)
        call b_chgmod
        jp b_kilbuf

;=====================================================================
;  BIOS AND DOS CALLS
;=====================================================================
;---------------------------------------------------------------------
;  KEYBOARD + JOYSTICK (ports 1 and 2). A = key, like CHGET:
;  arrows = arrows, button A = ENTER, button B = ESC. Joystick arrows
;  repeat while held down; buttons do not (they must be released).
;  joykey = 1 if the key came from the joystick.
;---------------------------------------------------------------------
b_chget:
        push hl
        push de
        push bc
gk_lp:  call b_breakx
        ld hl,(GETPNT)          ; key in the buffer?
        ld de,(PUTPNT)
        or a
        sbc hl,de
        jr nz,gk_kb
        call joyrd              ; A = joystick key (0 = none)
        ld hl,joyant
        cp (hl)
        jr z,gk_eq
        ld (hl),a               ; changed
        or a
        jr z,gk_lp              ; released
        ld b,a
        ld a,(JIFFY)
        add a,REPINI
        jr gk_joy
gk_eq:  cp 1Ch                  ; still pressed: only the arrows
        jr c,gk_lp              ; (1Ch-1Fh) repeat
        ld b,a
        ld a,(joyrep)
        ld c,a
        ld a,(JIFFY)
        sub c
        jp m,gk_lp
        ld a,(JIFFY)
        add a,REPRAP
gk_joy: ld (joyrep),a
        ld a,1
        ld (joykey),a
        ld a,b
        jr gk_x
gk_kb:  xor a
        ld (joykey),a
        ld hl,CHGET
        call bios_h
gk_x:   pop bc
        pop de
        pop hl
        ret

; A = joystick key now (0 = none; diagonals = none)
joyrd:  ld a,1
        call b_gtstck
        or a
        jr nz,jr_dir
        ld a,2
        call b_gtstck
        or a
        jr nz,jr_dir
        ld bc,0104h             ; GTTRIG 1 and 2 = button A
jr_t:   ld a,b
        push bc
        call b_gttrig
        pop bc
        or a
        jr nz,jr_bt
        inc b
        dec c
        jr nz,jr_t
        ret                     ; A = 0
jr_bt:  ld a,b                  ; 1, 2 = A; 3, 4 = B
        cp 3
        ld a,K_ENTER
        ret c
        ld a,K_ESC
        ret
jr_dir: ld e,a
        ld d,0
        ld hl,jstab-1
        add hl,de
        ld a,(hl)
        ret
jstab:  db K_UP,0,K_RIGHT,0,K_DOWN,0,K_LEFT,0

b_gtstck:
        push hl
        ld hl,GTSTCK
        jr bios
b_gttrig:
        push hl
        ld hl,GTTRIG
        jr bios
b_breakx:
        push hl
        ld hl,BREAKX
        jr bios
bios_h: push hl                 ; HL = BIOS routine
        jr bios
b_chgmod:
        push hl
        ld hl,CHGMOD
        jr bios
b_kilbuf:
        push hl
        ld hl,KILBUF
        jr bios
b_disscr:
        push hl
        ld hl,DISSCR
        jr bios
b_enascr:
        push hl
        ld hl,ENASCR
bios:   ld (biosad),hl
        pop hl
        push ix
        push iy
        ld ix,(biosad)
        ld iy,(EXPTBL-1)
        call CALSLT
        ei
        pop iy
        pop ix
        ret

        if V_DOS1 = 0
dos:    push ix
        push iy
        call BDOS
        pop iy
        pop ix
        ret
        else
;---------------------------------------------------------------------
;  DOS 1: the DOS 2 file functions used by the magazine (43h open,
;  48h read, 4Ah seek, 45h close) are done with FCBs. The "handle"
;  is the FCB number (0 to NFCB-1). Names lose their folders.
;---------------------------------------------------------------------
dos:    push ix
        push iy
        ld (dosa),a
        ld a,c
        cp D_OPEN
        jr z,f_open
        cp D_READ
        jr z,f_read
        cp D_SEEK
        jr z,f_seek
        cp D_CLOSE
        jp z,f_close
        cp D_DEFAB
        jp z,f_defab
        cp D_TERM
        jr nz,dos_x
        ld c,D_TERM0
dos_x:  ld a,(dosa)
        call BDOS
dos_r:  pop iy
        pop ix
        ret
f_open: ld hl,fcbuse            ; DE = name. Returns A=0 and B = number
        ld b,0
fo_1:   ld a,(hl)
        or a
        jr z,fo_2
        inc hl
        inc b
        ld a,b
        cp NFCB
        jr c,fo_1
        ld a,0FFh
        jr dos_r
fo_2:   push hl
        push bc
        push de
        call fcbptr
        ex de,hl                ; DE = FCB
        pop hl                  ; HL = name
        call mkfcb
        push de
        ld c,F_OPEN
        call BDOS
        pop hl                  ; HL = FCB
        pop bc
        pop de                  ; DE -> fcbuse
        or a
        jr nz,dos_r
        inc a
        ld (de),a
        call fcbset             ; 1-byte record, position 0
        xor a
        jr dos_r
f_read: ld a,h                  ; B, DE = destination, HL = bytes
        or l
        jr z,dos_r
        push hl
        push bc
        ld c,F_DTA
        call BDOS
        pop bc
        call fcbptr
        ex de,hl
        pop hl
        ld c,F_RDBLK
        call BDOS               ; HL = bytes read
        xor a
        jr dos_r
f_seek: push hl                 ; B, A = 0 (start) or 2 (end), DE:HL
        push de
        call fcbptr
        ld a,(dosa)
        cp 2
        jr z,fs_end
        ld de,33                ; random record = position
        add hl,de
        pop de
        pop bc
        ld (hl),c
        inc hl
        ld (hl),b
        inc hl
        ld (hl),e
        inc hl
        ld (hl),d
        ld h,b
        ld l,c
        xor a
        jr dos_r
fs_end: pop de                  ; file size
        pop de
        ld de,16
        add hl,de
        ld e,(hl)
        inc hl
        ld d,(hl)
        inc hl
        ld a,(hl)
        inc hl
        ld h,(hl)
        ld l,a
        ex de,hl
        xor a
        jp dos_r
f_close:                        ; read only: just free the FCB (closing
        ld hl,fcbuse            ; would rewrite the directory, which fails
        ld e,b                  ; on a write-protected disk)
        ld d,0
        add hl,de
        ld (hl),d
        xor a
        jp dos_r
f_defab:
        ld hl,(DISKVE)
        ld (odiskv),hl
        ld hl,(BREAKV)
        ld (obreak),hl
        ld hl,pdiskv
        ld (DISKVE),hl
        ld hl,pbreak
        ld (BREAKV),hl
        xor a
        jp dos_r

; B = number -> HL = FCB
fcbptr: ld hl,fcbs
        ld de,FCBSZ
        inc b
fp_1:   dec b
        ret z
        add hl,de
        jr fp_1

; HL = FCB: 1-byte record and position 0 (preserves BC: B is the
; handle that f_open returns)
fcbset: push bc
        push hl
        ld de,14
        add hl,de
        ld (hl),1
        inc hl
        ld (hl),0
        ld de,33-15
        add hl,de
        xor a
        ld b,4
fs_1:   ld (hl),a
        inc hl
        djnz fs_1
        pop hl
        pop bc
        ret

; HL = path (folders are ignored), DE = FCB (preserved)
mkfcb:  push de
        ld b,FCBSZ
        xor a
fk_z:   ld (de),a
        inc de
        djnz fk_z
        ld b,h                  ; after the last \
        ld c,l
fk_s:   ld a,(hl)
        inc hl
        or a
        jr z,fk_s2
        cp 5Ch
        jr nz,fk_s
        ld b,h
        ld c,l
        jr fk_s
fk_s2:  ld h,b
        ld l,c
        pop de
        push de
        inc de                  ; name (8)
        ld b,8
        call fk_fld
fk_d:   ld a,(hl)               ; skip to the dot
        or a
        jr z,fk_e
        inc hl
        cp '.'
        jr nz,fk_d
fk_e:   pop de
        push de
        ld a,9
        add a,e
        ld e,a
        adc a,d
        sub e
        ld d,a
        ld b,3                  ; extension (3)
        call fk_fld
        pop de
        ret
fk_fld: ld a,(hl)
        or a
        jr z,fk_sp
        cp '.'
        jr z,fk_sp
        call upcase
        ld (de),a
        inc hl
        inc de
        djnz fk_fld
        ret
fk_sp:  ld a,' '
        ld (de),a
        inc de
        djnz fk_sp
        ret

; writes a file: HL = name, DE = data, BC = bytes. NZ = error
; (write-protected disk, disk full...)
wfile:  push bc
        push de
        ld de,wfcb
        call mkfcb
        xor a
        ld (derr),a
        inc a
        ld (wflag),a
        ld de,wfcb              ; delete the old one (if any) and create
        ld c,F_DEL
        call dos
        ld de,wfcb
        ld c,F_MAKE
        call dos
        pop de
        pop bc
        or a
        jr nz,wf_x
        push bc
        ld c,F_DTA
        call dos
        ld hl,wfcb
        call fcbset
        pop hl
        ld a,h
        or l
        jr z,wf_cl
        ld de,wfcb
        ld c,F_WRBLK
        call dos
wf_cl:  ld de,wfcb
        ld c,F_CLOSE
        call dos
        ld a,(derr)
wf_x:   ld b,a
        xor a
        ld (wflag),a
        ld a,b
        or a
        ret

; deletes file HL
delfile:
        ld de,wfcb
        call mkfcb
        ld a,1
        ld (wflag),a
        ld c,F_DEL
        call dos
        xor a
        ld (wflag),a
        ret

; empty RETURN.BAT: MAG.BAT ends
clrreturn:
        ld hl,fn_return
        ld bc,0
        jr wfile
        endif

; HL = address in VRAM page 1 (10000h+HL), A = 00h read / 40h write
vrpark: ld c,a
        ld a,h
        rlca
        rlca
        and 03h
        or 04h
        di
        out (99h),a
        ld a,8Eh
        out (99h),a
        ld a,l
        out (99h),a
        ld a,h
        and 3Fh
        or c
        out (99h),a
        ei
        ret

; brings the texts of the chosen language (lang) from VRAM and builds ptab
setlang:
        ld hl,VPARK
        ld a,(lang)
        or a
        jr z,sl_0
        ld de,lt_pt-lt_en
        add hl,de
        dec a
        jr z,sl_0
        ld de,lt_es-lt_pt
        add hl,de
sl_0:   xor a
        call vrpark
        ld hl,langbuf
        ld de,LANGSZ
sl_1:   in a,(98h)
        ld (hl),a
        inc hl
        dec de
        ld a,d
        or e
        jr nz,sl_1
        ld hl,langbuf
        ld de,ptab
        ld b,NSTR
sl_2:   ex de,hl
        ld (hl),e
        inc hl
        ld (hl),d
        inc hl
        ex de,hl
sl_3:   ld a,(hl)
        inc hl
        or a
        jr nz,sl_3
        djnz sl_2
        ret

; MSX2 or newer, with 128 KB of VRAM? (otherwise warn and quit)
chkhw:  ld a,(EXPTBL)
        ld hl,002Dh             ; MSX version in the ROM
        call RDSLT
        ei
        ld (msxver),a
        or a
        ld de,s_nomsx2
        jr z,hw_x
        ld a,(MODE)
        and 6
        cp 4
        ret nc
        ld de,s_novram
hw_x:   ld c,D_STROUT
        call BDOS
        ld c,D_TERM0
        jp BDOS

; R#25 (only exists on the MSX2+ V9958)
r25:    ld b,a
        ld a,(msxver)
        cp 2
        ret c
        ld a,b
        ld (RG25SAV),a
        ld c,25
        jp wrvdp

jphl:   jp (hl)

;=====================================================================
;  COVER - SCREEN 12 (YJK)
;  Returns Carry=1 if the file does not exist.
;=====================================================================
showcover:
        xor a
        ld (hascover),a
        ld (odir),a
        ld a,(msxver)           ; MSX2+ (V9958): COVER.SCC in SCREEN 12
        cp 2
        jr c,sc_8
        ld hl,fn_cover
        call sc_open
        ld a,08h                ; R#25: YJK=1, YAE=0  -> SCREEN 12
        jr z,sc_ok
sc_8:   ld hl,fn_cov8           ; MSX2 (V9938): COVER.SC8 in SCREEN 8
        call sc_open
        ld a,0
        jr z,sc_ok
        scf
        ret
sc_open:
        ld ix,iobj
        xor a                   ; A=0: do not empty the cache
        jp oopen
sc_ok:  push af
        ld a,1
        ld (hascover),a
        ld a,8
        call b_chgmod
        call vdpinit
        pop af
        call r25
        xor a
        call setwp
        xor a
        call showpg
        call b_disscr
        ld ix,iobj              ; BSAVE file? (starts with FEh)
        ld de,ibuf
        ld hl,1
        call oread
        ld a,(ibuf)
        ld hl,7
        cp 0FEh
        jr z,sc_hdr
        ld hl,0
sc_hdr: ld ix,iobj
        call oseek
        ld hl,0
        ld (vaddr),hl
        ld b,54272/IBUFSZ+1     ; blocks of IBUFSZ >= 54272
sc_lp:  push bc
        ld ix,iobj
        ld de,ibuf
        ld hl,IBUFSZ
        call oread
        ld a,h
        or l
        jr z,sc_end
        push hl
        ld hl,(vaddr)
        call setwrt
        pop bc
        ld hl,ibuf
        call vout
        ld hl,(vaddr)
        ld de,IBUFSZ
        add hl,de
        ld (vaddr),hl
        pop bc
        djnz sc_lp
        jr sc_done
sc_end: pop bc
sc_done:
        ld ix,iobj
        call oclose
        call b_enascr
        or a
        ret

;=====================================================================
;  MENU
;=====================================================================
drawmenu:
        ld a,(vpage)
        call setwp
        call cls
        call drawmimgs          ; menu pictures
        ; header
        call headbar
        ld hl,COL0X
        ld (cur_x),hl
        ld a,1
        ld (cur_y),a
        ld a,(magtitle)
        or a
        jr z,dm_def
        ld hl,magtitle
        call drawcodes
        jr dm_1
dm_def: ld hl,(p_title)
        call drawstr
dm_1:   ; "Contents"
        ld a,E_INDEX
        call usecolor
        ld hl,(lst_x)
        ld de,10
        add hl,de
        ld (cur_x),hl
        ld a,(lst_y)
        sub 18
        ld (cur_y),a
        ld hl,(p_index)
        call drawstr
        ld hl,(lst_w)           ; rule
        ld de,-20
        add hl,de
        ex de,hl
        ld hl,(lst_x)
        ld bc,10
        add hl,bc
        ld a,(lst_y)
        sub 6
        ld b,a
        ld c,1
        ld a,(fg)
        call rect
        call drawlist
        call drawsum
        call drawmtxt           ; texts without a link (@TEXT), after
        call footbar
        ld hl,COL0X
        ld (cur_x),hl
        ld hl,(p_menuhelp)
        call drawstr
        ld hl,370               ; cache size
        ld (cur_x),hl
        ld a,(cachok)
        or a
        ld hl,(p_nocache)
        jp z,drawstr
        ld hl,s_cache
        call drawstr
        ld a,(psize+2)          ; KB = psize / 1024
        rrca
        rrca
        and 0C0h
        ld b,a
        ld a,(psize+1)
        rrca
        rrca
        and 3Fh
        or b
        call drawnum
        ld hl,s_kb
        jp drawstr

; texts without a link (@TEXT), in the TEXTO colors
drawmtxt:
        ld a,(nmtxt)
        or a
        ret z
        ld a,E_TEXT
        call usecolor
        ld a,(nmtxt)
        ld b,a
        ld hl,mtexts
dmt_1:  push bc
        push hl
        ld e,(hl)
        inc hl
        ld d,(hl)
        inc hl
        ld (cur_x),de
        ld a,(hl)
        ld (cur_y),a
        inc hl
        call drawcodes
        pop hl
        ld de,MTXSZ
        add hl,de
        pop bc
        djnz dmt_1
        ret

; summary window of the selected item: the @SUMMARY lines after it in
; MENU.TXT (read again from the cache), with the words wrapped
drawsum:
        ld a,(sumon)
        or a
        ret z
        ld a,(sel)
        call entabs
        ld de,13
        add hl,de
        ld e,(hl)
        inc hl
        ld d,(hl)
        push de
        ld a,E_SUM
        call usecolor
        pop de
        push de
        ld a,d                  ; item without a summary: the window
        or e                    ; area becomes paper again
        ld a,(k_paper)
        jr z,ds_0
        ld a,(fg)               ; frame (ink) and inside (background)
ds_0:   push af
        ld hl,(sw_x)
        ld de,(sw_w)
        ld a,(sw_y)
        ld b,a
        ld a,(sw_h)
        ld c,a
        pop af
        call rect
        pop de
        ld a,d
        or e
        ret z
        push de
        ld hl,(sw_x)            ; SCREEN 7 fills pairs of dots: the
        inc hl                  ; inside starts 2 dots in, so the left
        inc hl                  ; line stays
        ld de,(sw_w)
        dec de
        dec de
        dec de
        dec de
        ld a,(sw_y)
        inc a
        ld b,a
        ld a,(sw_h)
        sub 2
        ld c,a
        ld a,(bg)
        call rect
        xor a
        ld (odir),a
        ld hl,fn_menu
        ld ix,tobj
        call oopen
        pop hl
        ret nz
        call tseek
        ld a,(sw_y)
        add a,3
        ld (cur_y),a
        call ds_left
ds_lp:  call getch
        jp c,ds_end
        cp 0Ah
        jr z,ds_line
        cp ' '+1
        jr c,ds_lp
        ld hl,wbuf              ; word -> wbuf (up to 34 letters)
        ld b,0
ds_w:   ld e,a
        ld a,b
        cp 34
        jr nc,ds_w0
        ld (hl),e
        inc hl
        inc b
ds_w0:  push hl
        push bc
        call getch
        pop bc
        pop hl
        jr c,ds_w2
        cp ' '+1
        jr nc,ds_w
        push hl
        push bc
        call ungetch
        pop bc
        pop hl
ds_w2:  ld (hl),0
        ld l,b                  ; end = cur_x + letters*6
        ld h,0
        add hl,hl
        ld d,h
        ld e,l
        add hl,hl
        add hl,de
        ld de,(cur_x)
        add hl,de
        ex de,hl
        ld hl,(sw_x)            ; right limit = x + width - 4
        ld bc,(sw_w)
        add hl,bc
        ld bc,-4
        add hl,bc
        or a
        sbc hl,de
        jr nc,ds_fit
        ld hl,(sw_x)            ; does not fit: next line (if the line
        ld de,4                 ; already has something)
        add hl,de
        ld de,(cur_x)
        or a
        sbc hl,de
        jr z,ds_fit
        ld a,(cur_y)
        add a,LINEH
        ld (cur_y),a
        call ds_left
ds_fit: ld a,(sw_y)             ; the line must fit in the window
        ld hl,sw_h
        add a,(hl)
        dec a
        ld b,a
        ld a,(cur_y)
        add a,LINEH-1
        cp b
        jr nc,ds_end
        ld hl,wbuf
        call drawcodes
        call advx
        jp ds_lp
ds_line:                        ; another line: only if it is @SUMMARY
        call getch
        jr c,ds_end
        cp '@'
        jr nz,ds_end
        call readcmd
        ld hl,cmdbuf
        ld de,s_summary
        call streq
        jp z,ds_lp
ds_end: ld ix,tobj
        jp oclose
ds_left:
        ld hl,(sw_x)
        ld de,4
        add hl,de
        ld (cur_x),hl
        ret

; draws the visible items (mtop .. mtop+nvis-1) and the position
drawlist:
        ld a,E_MENU             ; clear the list area (the last page
        call usecolor             ; may have fewer items)
        ld a,(nvis)
        ld b,a
        add a,a
        add a,b
        add a,a
        add a,a
        ld c,a
        ld a,(lst_y)
        dec a
        ld b,a
        ld hl,(lst_x)
        ld de,(lst_w)
        ld a,(bg)
        call rect
        ld a,(mtop)
dl_lp:  ld hl,nent
        cp (hl)
        jr nc,drawpos
        ld b,a
        ld hl,mtop
        sub (hl)
        ld hl,nvis
        cp (hl)
        ld a,b
        jr nc,drawpos
        push af
        call drawitem
        pop af
        inc a
        jr dl_lp

; "1-13 of 40" right of "Contents", if the list does not fit whole
drawpos:
        ld a,(nvis)
        ld hl,nent
        cp (hl)
        ret nc
        ld a,E_INDEX
        call usecolor
        ld hl,(lst_x)
        ld de,(lst_w)
        add hl,de
        ld de,-100
        add hl,de
        push hl
        ld de,90
        ld a,(lst_y)
        sub 18
        ld b,a
        ld (cur_y),a
        ld c,11
        ld a,(bg)
        call rect
        pop hl
        ld (cur_x),hl
        ld a,(mtop)
        inc a
        call drawnum
        ld a,'-'
        call drawch
        call advx
        ld a,(mtop)             ; last = min(nent, mtop+nvis)
        ld hl,nvis
        add a,(hl)
        jr c,dp_1
        ld hl,nent
        cp (hl)
        jr c,dp_2
dp_1:   ld a,(nent)
dp_2:   call drawnum
        ld hl,(p_of)
        call drawstr
        ld a,(nent)
        jp drawnum

; keeps sel inside the window, scrolling a whole page of items.
; Carry = the window changed (read again from MENU.TXT)
ensvis: ld a,(sel)
        ld hl,mtop
        cp (hl)
        jr c,ev_up
        ld b,a
        ld a,(nvis)
        add a,(hl)
        jr c,ev_ok
        cp b
        jr z,ev_dn
        jr nc,ev_ok
ev_dn:  ld a,b                  ; below: sel becomes the first
        jr ev_set
ev_up:  ld b,a                  ; above: sel becomes the last
        ld a,(nvis)
        ld c,a
        ld a,b
        inc a
        sub c
        jr nc,ev_set
        xor a
ev_set: ld (mtop),a
        call loadwin
        scf
        ret
ev_ok:  or a
        ret

; A = item (0-254) -> HL = entry in the window (menutab)
entabs: ld hl,mtop
        sub (hl)
        jp entptr

; draws menu item A (highlighted if A == sel)
drawitem:
        ld (tmpi),a
        ld hl,mtop
        sub (hl)
        ld b,a                  ; y = lst_y + (i-mtop)*12
        add a,a
        add a,b
        add a,a
        add a,a
        ld hl,lst_y
        add a,(hl)
        ld (cur_y),a
        ld hl,sel               ; colors: normal or selected item
        ld a,(tmpi)
        cp (hl)
        ld a,E_MENU
        jr nz,di_1
        ld a,E_SEL
di_1:   call usecolor
        ld a,(cur_y)
        dec a
        ld b,a
        ld c,12
        ld hl,(lst_x)
        ld de,(lst_w)
        ld a,(bg)
        call rect
        ld a,(mnum)             ; @NUMBERS OFF: title at the left edge
        or a
        ld de,10
        jr z,di_4
        ld hl,(lst_x)
        ld de,10
        ld a,(tmpi)
        inc a
        cp 100
        jr c,di_2b
        ld de,4                 ; 3 digits
di_2b:  cp 10
        jr nc,di_3
        ld de,16                ; align 1-digit numbers
di_3:   add hl,de
        ld (cur_x),hl
        call drawnum
        ld a,'.'
        call drawch
        call advx
        ld de,40
di_4:   ld hl,(lst_x)
        add hl,de
        ld (cur_x),hl
        ld a,(tmpi)
        call entabs
        push hl
        ld de,16
        add hl,de
        call drawcodes
        pop hl
        call isprog             ; program: append " >>"
        ret nz
        call advx
        ld a,0B4h
        call drawch
        jp advx

;=====================================================================
;  READING MENU.TXT
;  Format:  @TIT Name of the magazine
;            FILE.TXT Title of the article
;            ; comment
;=====================================================================
loadmenu:
        xor a
        ld (sel),a
        ld (magtitle),a
        ld (nmimg),a
        ld (lmwin),a
        ld (nmtxt),a
        ld (sumon),a
        ld (mtop),a
        call lmscan
        ret c
        ld hl,theme              ; what MENU.TXT defined is the menu theme
        ld de,thememenu
        ld bc,THEMESZ
        ldir
        ld a,(lst_y)            ; visible items = (200 - y) / 12
        ld b,a
        ld a,200
        sub b
        jr c,nv_1
        ld b,0
nv_d:   sub 12
        jr c,nv_e
        inc b
        jr nv_d
nv_e:   ld a,b
        cp MAXVIS+1
        jr c,nv_2
        ld a,MAXVIS
nv_2:   or a
        jr nz,nv_3
nv_1:   ld a,1
nv_3:   ld (nvis),a
        or a
        ret

; reads the window items again from MENU.TXT (starting at mtop)
loadwin:
        ld a,1
        ld (lmwin),a
        call lmscan
        xor a
        ld (lmwin),a
        ret

; walks MENU.TXT: counts the items (nent) and keeps those in the window;
; with lmwin = 0 also runs the @ commands
lmscan: xor a
        ld (nent),a
        ld (srcmem),a
        ld (odir),a
        ld (folderdir),a
        ld ix,tobj
        ld hl,fn_menu
        xor a
        call oopen
        jr z,lm_0
        scf
        ret
lm_0:   ld a,0FFh               ; no item read yet
        ld (eslot),a
        ld hl,0
        call tseek
lm_line:
        call getch
        jp c,lm_end
        cp ' '+1
        jr c,lm_line
        cp ';'
        jp z,lm_skip
        cp '@'
        jr z,lm_dir
        ld (tmpi),a             ; 1st letter of the file name
        ld a,(nent)
        cp MAXART
        jp nc,lm_skip
        ld hl,mtop              ; outside the window: just count
        sub (hl)
        jr c,lm_out
        cp MAXVIS
        jr nc,lm_out
        ld (eslot),a
        ld a,(tmpi)             ; give back the 1st letter and read the path
        call ungetch
        ld a,(folderdir)
        call readfname          ; fnbuf = name, A = folder
        push af
        ld a,(eslot)
        call entptr
        pop af
        push hl
        ld de,15
        add hl,de
        ld (hl),a               ; folder of the file (byte 15 of the entry)
        pop de
        ld hl,fnbuf
        ld bc,13
        ldir
        xor a                   ; bytes 13-14: position of the summary
        ld (de),a
        inc de
        ld (de),a
        ld a,(eslot)
        call entptr
        ld de,16
        add hl,de
        ld b,60
        call readcodes          ; title
        ld hl,nent
        inc (hl)
        jp lm_line
lm_out: ld a,0FFh               ; item outside the window
        ld (eslot),a
        ld hl,nent
        inc (hl)
        jp lm_skip
lm_dir: call readcmd
        ld hl,cmdbuf
        ld de,s_pasta
        call streq
        jp z,lm_folder
        ld de,s_dir
        call streq
        jp z,lm_folder
        ld de,s_summary
        call streq
        jp z,lm_sum
        ld a,(lmwin)            ; reading the window again: ignore the others
        or a
        jp nz,lm_skip
        ld hl,cmdbuf
        ld de,s_tit
        call streq
        jp z,lm_title
        ld de,s_titulo
        call streq
        jp z,lm_title
        ld de,s_img
        call streq
        jp z,lm_img
        ld de,s_imagem
        call streq
        jp z,lm_img
        call iscolor
        jp z,lm_color
        ld de,s_paleta
        call streq
        jp z,lm_pal
        ld de,s_lista
        call streq
        jp z,lm_list
        ld de,s_text
        call streq
        jp z,lm_text
        ld de,s_window
        call streq
        jp z,lm_win
        ld de,s_numbers
        call streq
        jp z,lm_num
        ld de,s_marcador
        call streq
        jp z,lm_bm
        ld de,s_bookmark
        call streq
        jp z,lm_bm
        ld de,s_lang
        call streq
        jr z,lm_lang
        ld de,s_idioma
        call streq
        jp nz,lm_skip
lm_lang:                        ; @LANG PT | EN | ES
        call skipsp
        call readcmd
        ld hl,(cmdbuf)          ; L = 1st letter, H = 2nd
        ld a,l
        ld c,1
        cp 'P'                  ; PT, PORTUGUES
        jr z,ll_1
        inc c
        cp 'S'                  ; SPANISH
        jr z,ll_1
        ld a,h
        cp 'S'                  ; ES, ESPANOL
        jr z,ll_1
        ld c,0                  ; EN, ENGLISH or anything else
ll_1:   ld a,c
        ld (lang),a
        jp lm_skip
; @SUMMARY text: summary of the item above (several lines continue it).
; Keeps the position of the text in bytes 13-14 of the entry.
lm_sum: ld a,1
        ld (sumon),a
        ld a,(eslot)
        cp 0FFh
        jp z,lm_skip            ; item outside the window
        call entptr
        ld de,13
        add hl,de
        ld a,(hl)
        inc hl
        or (hl)
        jp nz,lm_skip           ; continuation line
        push hl
        call curpos
        ex de,hl
        pop hl
        ld (hl),d
        dec hl
        ld (hl),e
        jp lm_skip
; @TEXT x y text: text without a link on the menu screen
lm_text: ld a,(nmtxt)
        cp MAXMTXT
        jp nc,lm_skip
        call mul64
        push hl
        call readnum
        ex de,hl
        pop hl
        ld (hl),e
        inc hl
        ld (hl),d
        inc hl
        push hl
        call readnum
        ld a,l
        pop hl
        ld (hl),a
        inc hl
        ld b,60
        call readcodes
        ld hl,nmtxt
        inc (hl)
        jp lm_line
; @WINDOW x y width height: where the summaries appear
lm_win: call readnum
        ld (sw_x),hl
        call readnum
        ld a,l
        cp 182                  ; the window ends above the footer (y 199)
        jr c,lw_1
        ld a,182
lw_1:   ld (sw_y),a
        call readnum
        ld (sw_w),hl
        call readnum
        ld a,(sw_y)
        ld b,a
        ld a,198
        sub b                   ; room left above the footer (16 or more)
        cp l
        jr c,lw_2
        ld a,l
lw_2:   cp 16                   ; at least one line
        jr nc,lw_3
        ld a,16
lw_3:   ld (sw_h),a
        jp lm_skip
; @NUMBERS OFF (NO, N, 0): contents without numbers
lm_num: call skipsp
        call readcmd
        ld hl,(cmdbuf)
        ld a,l
        ld c,0
        cp 'N'
        jr z,ln_1
        cp '0'
        jr z,ln_1
        cp 'O'
        jr nz,ln_0
        ld a,h
        cp 'F'
        jr z,ln_1
ln_0:   inc c
ln_1:   ld a,c
        ld (mnum),a
        jp lm_skip
; A -> HL = mtexts + A*64
mul64:  ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld de,mtexts
        add hl,de
        ret

lm_bm:  ld a,1                  ; @MARCADOR: keeps the reading position
        ld (bmon),a
        jr lm_skip
lm_title: ld hl,magtitle
        ld b,80
        call readcodes
        jp lm_line
lm_skip:
        call skipline
        jp lm_line
lm_end: ld ix,tobj
        call oclose
        or a
        ret

; @IMG FILE.IMG [x [y]]  - picture on the menu (x in dots, 0 to 511)
lm_img: ld a,(nmimg)
        cp MAXMIMG
        jp nc,lm_skip
        xor a                   ; MENU.TXT paths: magazine folder
        call readfname
        ld a,(fnbuf)
        or a
        jp z,lm_skip
        ld a,(nmimg)            ; HL = mimgs + n*17
        ld l,a
        ld h,0
        ld d,h
        ld e,l
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,de
        ld de,mimgs
        add hl,de
        push hl
        ex de,hl
        ld hl,fnbuf
        ld bc,13
        ldir
        call readnum            ; x (no number = right aligned)
        jr nc,li_x
        ld hl,0FFFFh
li_x:   ex de,hl
        pop hl
        push hl
        ld bc,13
        add hl,bc
        ld (hl),e
        inc hl
        ld (hl),d
        inc hl
        push hl
        call readnum            ; y (no number = top of the list)
        ld a,l
        jr nc,li_y
        ld a,0FFh
li_y:   pop hl
        ld (hl),a
        pop hl
        ld de,16
        add hl,de
        ld a,(fdir)
        ld (hl),a
        ld hl,nmimg
        inc (hl)
        jp lm_skip

;  @PASTA ARTIGOS   - folder for the next items (no name = the magazine's)
lm_folder: call readpath
        ld hl,wbuf
        ld a,(hl)
        cp 5Ch
        jr nz,lp_1
        inc hl                  ; \ARTIGOS = ARTIGOS
lp_1:   push hl
lp_2:   ld a,(hl)               ; remove the trailing \
        or a
        jr z,lp_3
        inc hl
        jr lp_2
lp_3:   pop de
        or a
        sbc hl,de
        jr z,lp_4
        add hl,de
        dec hl
        ld a,(hl)
        cp 5Ch
        jr nz,lp_4
        ld (hl),0
lp_4:   ex de,hl
        call regdir
        ld (folderdir),a
        jp lm_skip

lm_color: call do_color
        jp lm_line
lm_pal: call do_pal
        jp lm_line

; Z if cmdbuf is COR or CORES
iscolor:  ld hl,cmdbuf
        ld de,s_cor
        call streq
        ret z
        ld de,s_cores
        jp streq

; @COR ELEMENT ink [background]   (colors 0 to 15)
;   recognizes the element by letters 2 to 4 (readcmd removes accents)
do_color: call skipsp
        call readcmd
        ld b,0
        ld hl,s_elems
lc_1:   ld a,(hl)
        or a
        jp z,dc_skip            ; unknown element
        push hl
        ld de,cmdbuf+1
        ld c,3
lc_2:   ld a,(de)
        cp (hl)
        jr nz,lc_3
        inc hl
        inc de
        dec c
        jr nz,lc_2
lc_3:   pop hl
        jr z,lc_ok
        inc hl
        inc hl
        inc hl
        inc b
        jr lc_1
lc_ok:  ld a,b
        cp NCOLEL
        jr z,lc_brd
        add a,a                 ; HL = colors + 2*element
        ld e,a
        ld d,0
        ld hl,colors
        add hl,de
        push hl
        call readnum            ; ink
        ld a,l
        pop hl
        jp c,dc_skip
        and 0Fh
        ld (hl),a
        inc hl
        push hl
        call readnum            ; background (optional)
        ld a,l
        pop hl
        jp c,dc_skip
        and 0Fh
        ld (hl),a
        jp dc_skip
lc_brd: call readnum            ; BORDA color
        ld a,l
        jp c,dc_skip
        and 0Fh
        ld (border),a
        jp dc_skip

; @PALETA color R G B   (color 0 to 15; R, G and B from 0 to 7)
do_pal: call readnum
        jp c,dc_skip
        ld a,l
        and 0Fh
        add a,a
        ld e,a
        ld d,0
        ld hl,palette
        add hl,de
        push hl
        call readnum            ; R
        ld a,l
        jr c,lp_x
        and 7
        rlca
        rlca
        rlca
        rlca
        ld b,a
        push bc
        call readnum            ; G
        pop bc
        jr c,lp_x
        ld a,l
        and 7
        ld c,a
        push bc
        call readnum            ; B
        pop bc
        jr c,lp_x
        ld a,l
        and 7
        or b
        pop hl
        ld (hl),a               ; 0RRR0BBB
        inc hl
        ld (hl),c               ; 00000GGG
        jp dc_skip
lp_x:   pop hl
dc_skip:
        jp skipline

; @LISTA x y width   - position of the article list (optional)
lm_list: call readnum
        jr c,ll_e
        ld (lst_x),hl
        call readnum
        jr c,ll_e
        ld a,l
        ld (lst_y),a
        call readnum
        jr c,ll_e
        ld (lst_w),hl
ll_e:   jp lm_skip

; skips spaces and tabs (does not go past the end of the line)
skipsp: call getch
        jr c,ss_e
        cp 0Ah
        jp z,ungetch
        cp ' '+1
        jr c,skipsp
        jp ungetch
ss_e:   xor a
        jp ungetch

; reads a decimal number: HL = value, Carry = there was no number on the line
readnum:
        call skipsp
        call getch
        jr c,rn_no
        cp ','
        jr nz,rn_0
        call skipsp             ; accepts "10, 20"
        call getch
        jr c,rn_no
rn_0:   ld hl,0
        sub '0'
        cp 10
        jr nc,rn_un
rn_1:   push de
        ld d,h                  ; HL = HL*10 + A
        ld e,l
        add hl,hl
        add hl,hl
        add hl,de
        add hl,hl
        ld e,a
        ld d,0
        add hl,de
        pop de
        push hl                 ; getch changes HL
        call getch
        pop hl
        jr c,rn_ok
        sub '0'
        cp 10
        jr c,rn_1
        add a,'0'
        push hl
        call ungetch
        pop hl
rn_ok:  or a
        ret
rn_un:  add a,'0'
        call ungetch
        scf
        ret
rn_no:  xor a
        call ungetch
        scf
        ret

; draws the menu pictures (before the list, which goes on top)
drawmimgs:
        ld a,(nmimg)
        or a
        ret z
        ld b,a
        ld hl,mimgs
dmi_lp: push bc
        push hl
        call drawmimg
        pop hl
        ld de,MIMGSZ
        add hl,de
        pop bc
        djnz dmi_lp
        ret

drawmimg:
        ld (mimp),hl
        ld de,16
        add hl,de
        ld a,(hl)
        ld (odir),a
        ld hl,(mimp)
        ld ix,iobj
        xor a
        call oopen
        jp nz,dmi_nf
        ld ix,iobj              ; header: width, height
        ld de,ihdr
        ld hl,4
        call oread
        ld hl,(ihdr)
        inc hl
        srl h
        rr l
        ld (ibpr),hl            ; bytes per line
        ld a,h
        or l
        jp z,dmi_cl
        ld a,(ihdr+3)
        or a
        ld a,(ihdr+2)
        jr z,dmi_h
        ld a,212
dmi_h:  ld (ih),a
        ; x in dots -> byte; FFFFh = right aligned
        ld hl,(mimp)
        ld de,13
        add hl,de
        ld e,(hl)
        inc hl
        ld d,(hl)
        inc hl
        ld a,(hl)               ; y
        cp 0FFh
        jr nz,dmi_y
        ld a,(lst_y)
dmi_y:  cp 212
        jr nc,dmi_cl
        ld (cur_y),a
        ld a,d
        and e
        inc a
        jr nz,dmi_x
        ld hl,496               ; right: x = 496 - width
        ld bc,(ibpr)
        or a
        sbc hl,bc
        jr c,dmi_x0
        or a
        sbc hl,bc
        jr nc,dmi_x1
dmi_x0: ld hl,0
dmi_x1: ex de,hl
dmi_x:  ld a,d                  ; x >= 512: nothing to draw
        cp 2
        jr nc,dmi_cl
        rra
        ld a,e
        rra
        ld (ixb),a              ; VRAM byte (2 dots per byte)
        cpl                     ; 256 - ixb bytes fit
        inc a                   ; (A=0 means 256)
        ld c,a
        ld hl,(ibpr)
        ld a,h
        or a
        jr nz,dmi_w             ; picture with 512+ dots: crop
        ld a,c
        or a
        jr z,dmi_w2             ; 256 fit: use the whole width
        ld a,l
        cp c
        jr c,dmi_w2
dmi_w:  ld l,c
dmi_w2: ld a,l
        ld (iwd),a
        ld a,(cur_y)            ; height = min(h, 212 - y)
        ld c,a
        ld a,212
        sub c
        ld b,a
        ld a,(ih)
        cp b
        jr c,dmi_h2
        ld a,b
dmi_h2: ld (ihd),a
        call imgblit
dmi_cl: ld ix,iobj
        jp oclose
dmi_nf: ld a,E_WARN            ; picture not found: [? NAME]
        call usecolor
        ld hl,(mimp)
        ld de,14
        add hl,de
        ld a,(hl)
        cp 2
        ld hl,300
        jr nc,dmn_1             ; no x: on the right side
        dec hl                  ; get x back (A = high byte)
        ld l,(hl)
        ld h,a
dmn_1:  ld (cur_x),hl
        ld hl,(mimp)
        ld de,15
        add hl,de
        ld a,(hl)
        cp 0FFh
        jr nz,dmn_2
        ld a,(lst_y)
dmn_2:  cp 200
        jr c,dmn_3
        ld a,188
dmn_3:  ld (cur_y),a
        ld hl,s_noimg
        call drawstr
        ld hl,(mimp)
        call drawascii
        ld a,']'
        call drawch
        jp advx

;=====================================================================
;  ARTICLE
;  The page is drawn on the hidden VRAM page and shown all at
;  once. Then the next page is pre-drawn (video cache).
;=====================================================================
article:
        ld (curart),a
        call entabs
artent: ld (curent),hl          ; HL = entry (menu or link)
        push hl
        ld de,15
        add hl,de
        ld a,(hl)
        ld (odir),a
        ld (artdir),a           ; @IMG and @BOTAO: relative to this folder
        pop hl
        push hl
        ld ix,tobj
        ld a,1                  ; may empty the cache if there is no room
        call oopen
        pop hl
        jr z,ar_ok
        ; article not found: warn in the footer
        call footbar
        ld hl,COL0X
        ld (cur_x),hl
        ld hl,(p_noart)
        call drawstr
        call b_kilbuf
        call b_chget
        ret
ar_ok:  ld de,16
        add hl,de
        ld (arttitle),hl
        call arttheme
        xor a
        ld (pg),a
        ld (knownf),a
        ld (pagecm),a
        ld hl,0
        ld (pagepos),hl
        ld a,0FFh
        ld (lastpg),a
        ld (hidpg),a
        ld a,(resflag)          ; back from a program: same page
        or a
        jr z,ar_show
        xor a
        ld (resflag),a
        ld a,(respg)
        cp MAXPG
        jr nc,ar_show
        ld (pg),a
        ld (knownf),a           ; previous pages: position unknown
        call pgptr
        ld de,(resoff)
        ld (hl),e
        inc hl
        ld (hl),d
        call pcmptr
        ld a,(rescm)
        ld (hl),a
ar_show:
        ld a,0FFh               ; no button chosen
        ld (btsel),a
        ld a,(hidpg)            ; already ready on the hidden page?
        ld b,a
        ld a,(pg)
        cp b
        jr z,ar_flip
        call sethid
        xor a
        ld (abortok),a
        ld a,(pg)
        call renderp
ar_flip:
        ld a,(newpal)           ; 1st page: switch to the article theme
        or a                    ; at the very moment it appears
        call nz,applytheme
        ld a,(vpage)            ; show the ready page
        xor 1
        call showpg
        ld a,0FFh
        ld (hidpg),a
        ld a,(lastpg)           ; pre-draw the next one
        ld b,a
        ld a,(pg)
        cp b
        jr z,ar_key
        call sethid
        ld a,1
        ld (abortok),a
        ld a,(pg)
        inc a
        call renderp
        jr c,ar_key             ; interrupted by a key
        ld a,(pg)
        inc a
        ld (hidpg),a
ar_key: call b_chget
        ld b,a                  ; joystick: up/down choose a button
        ld a,(joykey)           ; (if the page has buttons)
        or a
        ld a,b
        jr z,ak_0
        cp K_DOWN
        jp z,ar_jdn
        cp K_UP
        jp z,ar_jup
ak_0:   cp K_ESC
        jp z,ar_exit
        cp K_RIGHT
        jr z,ar_next
        cp K_DOWN
        jr z,ar_next
        cp ' '
        jr z,ar_ent
        cp K_ENTER
        jr z,ar_ent
        cp 09h
        jp z,ar_tab
        cp '1'
        jr c,ak_1
        cp '1'+MAXBTN
        jp c,ar_num
ak_1:
        cp K_LEFT
        jr z,ar_prev
        cp K_UP
        jr z,ar_prev
        and 0DFh
        cp 'C'
        jr z,ar_cols
        jr ar_key
ar_next:
        ld a,(lastpg)
        ld b,a
        ld a,(pg)
        cp b
        jr z,ar_key
        inc a
        ld (pg),a
        jp ar_show
ar_ent: ld a,(btsel)             ; ENTER with a chosen button: run it
        inc a
        jr z,ar_next
        dec a
        jp ar_run
ar_prev:
        ld a,(pg)
        or a
        jr z,ar_key
        dec a
        ld (pg),a
        ld hl,knownf            ; position known?
        cp (hl)
        jp nc,ar_show
        call sethid             ; recompute pages 0..pg-1 hidden
        xor a
        ld (abortok),a
        ld (knownf),a
ar_rc:  ld hl,pg
        cp (hl)
        jr nc,ar_rc2
        push af
        call renderp
        pop af
        inc a
        jr ar_rc
ar_rc2: ld a,0FFh
        ld (hidpg),a
        jp ar_show
ar_cols:                        ; toggle 1 / 2 columns
        ld a,(ncols)
        xor 3
        ld (ncols),a
        ld a,0FFh
        ld (lastpg),a
        ld (hidpg),a
        jp ar_show
ar_exit:
        ld ix,tobj
        call oclose
        jp bmsave

; --- @LINK (or @BOTAO with an article): opens another article. The
; open one goes to the history (frames) with its page; ESC in the new
; article comes back to it. HL = button entry.
ar_link:
        ld a,(lnkdep)
        cp MAXLNK
        jp nc,ar_key            ; too many levels: ignore
        push hl
        call frptr              ; frame = copy of the open entry
        ex de,hl
        ld hl,(curent)
        ld bc,80
        ldir
        call herepos            ; + page, code flag, position
        call frptr
        ld de,13
        add hl,de
        ld a,(respg)
        ld (hl),a
        inc hl
        ld a,(rescm)
        ld (hl),a
        ld de,77-14
        add hl,de
        ld de,(resoff)
        ld (hl),e
        inc hl
        ld (hl),d
        pop hl                  ; new entry: name and folder of the link
        push hl
        ld de,lnkent
        ld bc,13
        ldir
        pop hl
        push hl
        ld de,18
        add hl,de
        ld a,(hl)
        ld (lnkent+15),a
        pop hl
        ld de,16                ; title = text of the link
        add hl,de
        ld a,(hl)
        inc hl
        ld h,(hl)
        ld l,a
        call tseek
        ld hl,lnkent+16
        ld b,60
        call readcodes
        ld a,(lnkent+16)
        or a
        jr nz,al_1
        ld hl,lnkent            ; no text: the file name
        ld de,lnkent+16
        ld bc,13
        ldir
al_1:   ld ix,tobj
        call oclose
        ld hl,lnkdep
        inc (hl)
        ld hl,lnkent
        call artent             ; returns with ESC (or article not found)
        ld hl,lnkdep            ; back: reopen the previous one on its page
        dec (hl)
        call frptr
        push hl
        ld de,13
        add hl,de
        ld a,(hl)
        ld (respg),a
        inc hl
        ld a,(hl)
        ld (rescm),a
        ld de,77-14
        add hl,de
        ld e,(hl)
        inc hl
        ld d,(hl)
        ld (resoff),de
        ld a,1
        ld (resflag),a
        pop hl
        ld a,(lnkdep)
        or a
        jr nz,al_2
        ld a,(curart)           ; level 0: the article of the contents
        jp article
al_2:   ld de,lnkent
        ld bc,80
        ldir
        ld hl,lnkent
        jp artent

; HL = frames + lnkdep*80
frptr:  ld a,(lnkdep)
        call mul80
        ld de,frames
        add hl,de
        ret

; --- buttons of the visible page ---
ar_num: sub '1'                 ; key 1-4: run the button
        ld hl,nbtn
        ld c,a
        ld a,(vpage)
        ld e,a
        ld d,0
        add hl,de
        ld a,c
        cp (hl)
        jp nc,ar_key
ar_run: ld c,a                  ; A = button: save where to come back
        ld a,(vpage)
        ld b,c
        ld c,a
        ld a,b
        call btptr
        push hl
        call isprog             ; not a program: link to an article
        pop hl
        jp nz,ar_link
        push hl
        call savepos
        pop hl
        push hl                 ; folder of the program
        ld de,18
        add hl,de
        ld a,(hl)
        ld (odir),a
        pop hl
        call runprog            ; only returns if it could not run it
        ld a,(pg)               ; redraw the footer
        ld (rpg),a
        call artfoot
        jp ar_key
ar_jdn: call nbtnv
        jp z,ar_next
        jr ar_tab
ar_jup: call nbtnv
        jp z,ar_prev
        ld b,a                  ; previous button
        ld a,(btsel)
        push bc
        cp 0FFh
        call nz,btdraw0
        pop bc
        ld a,(btsel)
        or a
        jr z,aj_w
        cp 0FFh
        jr z,aj_w
        dec a
        jr at_t1
aj_w:   ld a,b
        dec a
        jr at_t1
nbtnv:  ld a,(vpage)            ; A = buttons of the visible page (Z = 0)
        ld e,a
        ld d,0
        ld hl,nbtn
        add hl,de
        ld a,(hl)
        or a
        ret
ar_tab: call nbtnv              ; TAB: next button
        jp z,ar_key
        ld b,a
        ld a,(btsel)
        push bc
        cp 0FFh
        call nz,btdraw0         ; remove the highlight from the current one
        pop bc
        ld a,(btsel)
        inc a
        cp b
        jr c,at_t1
        xor a
at_t1:  ld (btsel),a
        ld c,1
        call btdraw
        jp ar_key

; redraws button A of the visible page (C = 1 highlighted)
btdraw0:
        ld c,0
btdraw: push bc
        push af
        ld a,(vpage)
        call setwp
        pop af
        push af
        ld c,a
        ld a,(vpage)
        ld b,c
        ld c,a
        ld a,b
        call btptr
        push hl
        ld de,16                ; text: read it again from the file
        add hl,de
        ld a,(hl)
        inc hl
        ld h,(hl)
        ld l,a
        call tseek
        ld hl,wbuf
        ld b,34
        call readcodes
        pop hl
        call btlabel
        pop af
        pop bc
        jp drawbtn

; HL = entry; if the text (wbuf) is empty use the program name
btlabel:
        ld a,(wbuf)
        or a
        ret nz
        push hl
        ld de,wbuf
        ld bc,13
        ldir
        pop hl
        ret

; draws the button: HL = entry, A = index, C = 1 highlighted
drawbtn:
        ld (btidx),a
        push hl
        ld a,E_BTN
        dec c
        jr nz,dbt_1
        ld a,E_SEL
dbt_1:  call usecolor
        pop hl
        ld de,13
        add hl,de
        ld e,(hl)
        inc hl
        ld d,(hl)
        inc hl
        ld (cur_x),de
        ld a,(hl)
        ld (cur_y),a
        ld hl,wbuf              ; width = (letters + 6) * 6
        ld b,6
dbt_2:  ld a,(hl)
        or a
        jr z,dbt_3
        inc hl
        inc b
        jr dbt_2
dbt_3:  ld l,b
        ld h,0
        add hl,hl
        ld d,h
        ld e,l
        add hl,hl
        add hl,de
        ex de,hl
        ld hl,(cur_x)
        ld a,(cur_y)
        ld b,a
        ld c,LINEH
        ld a,(bg)
        call rect
        call advx
        ld a,(btidx)
        inc a
        call drawnum
        call advx
        ld a,0B4h               ; >>
        call drawch
        call advx
        call advx
        ld hl,wbuf
        jp drawcodes

; A = button index, C = VRAM page -> HL = entry
btptr:  push de
        ld b,a
        ld a,c
        add a,a
        add a,a
        add a,b
        ld l,a                  ; HL = n * 19
        ld h,0
        ld d,h
        ld e,l
        add hl,hl
        push hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,de
        pop de
        add hl,de
        ld de,bttab
        add hl,de
        pop de
        ret

; HL = pagecm + pg
pcmptr: ld a,(pg)
        ld e,a
        ld d,0
        ld hl,pagecm
        add hl,de
        ret

; Article theme: starts from the default and applies the @COR/@PALETA at
; the start of the file (before the first text, @TIT, @IMG, @COL or @PAG).
arttheme:
        ld hl,themedef
        ld de,theme
        ld bc,THEMESZ
        ldir
        ld a,1
        ld (newpal),a
        ld hl,0
        call tseek
at_lp:  call getch
        ret c
        cp ' '+1
        jr c,at_lp              ; blank lines
        cp '@'
        ret nz                  ; text: the header is over
        call readcmd
        ld a,(cmdbuf)
        cp '@'
        ret z                   ; @@ = text
        call iscolor
        jr z,at_color
        ld de,s_paleta
        call streq
        jr z,at_pal
        ld de,s_header
        call streq
        jr z,at_head
        ld hl,s_contentkw        ; commands that draw something: stop
at_c1:  ld a,(hl)
        or a
        jr z,at_com
        ex de,hl
        ld hl,cmdbuf
        push de
        call streq
        pop hl
        ret z
at_c2:  ld a,(hl)               ; next word of the list
        inc hl
        or a
        jr nz,at_c2
        jr at_c1
at_com: call skipline           ; other @: comment
        jr at_lp
at_color: call do_color
        jr at_lp
at_pal: call do_pal
        jr at_lp
at_head: ld hl,hdrbuf           ; @HEADER text: title of the top bar
        ld b,60
        call readcodes
        ld hl,hdrbuf
        ld (arttitle),hl
        jr at_lp

;=====================================================================
;  EXTERNAL PROGRAMS
;  MSX-DOS 2 does not load a .COM from inside another one. The magazine
;  stores the command in environment variables and quits; MAG.BAT runs the
;  program and then calls itself, reopening the magazine:
;      SET MAGBAT=1 / SET MAGPROG= / SET MAGRET= / MAGAZINE
;      %MAGPROG% / %MAGRET%
;  MAGPOS says where the magazine was (article, page, position...).
;=====================================================================
; HL = program name. Only returns (Carry) if it could not run it.
runprog:
        if V_DOS1
;  DOS 1 (no environment variables): the magazine writes RETURN.BAT with
;  the program and "MAG", and MAGPOS.DAT with the position. MAG.BAT is
;      MAGAZINE / RETURN
;  and RETURN.BAT ends by calling MAG again.
        push hl
        ld de,fn_return          ; does the disk have the RETURN.BAT of MAG.BAT?
        ld a,1
        ld c,D_OPEN
        call dos
        pop hl
        or a
        jp nz,px_nob
        push hl
        ld c,D_CLOSE
        call dos
        pop hl
        push hl                 ; BASIC PROG.BAS or PROG / MAG
        call isbas
        ld de,envbuf
        jr nz,px_1
        ld hl,s_basic
        call strcpy
        pop hl
        call strcpy             ; just the name: on DOS 1 everything is in the root
        jr px_2
px_1:   pop hl                  ; .COM/.BAT: the DOS 1 COMMAND.COM
px_1a:  ld a,(hl)               ; wants the name without the extension
        or a
        jr z,px_1b
        cp '.'
        jr z,px_1b
        ld (de),a
        inc hl
        inc de
        jr px_1a
px_1b:  xor a
        ld (de),a
px_2:   ld hl,s_retmag
        call strcpy
        ld hl,fn_return
        call px_write
        jr nz,px_prot
        call px_pos             ; MAGPOS.DAT
        ld hl,fn_magpos
        call px_write
        jr nz,px_prot
        jp doexit
px_prot:
        ld hl,(p_protect)
        jp px_msg
        else
        push hl
        ld hl,s_magbat          ; was it opened by MAG.BAT?
        ld de,envbuf
        ld b,80
        ld c,D_GENV
        call dos
        pop hl
        or a
        jp nz,px_nob
        ld a,(envbuf)
        or a
        jp z,px_nob
        push hl                 ; MAGPROG = [BASIC ]name
        call isbas
        ld de,envbuf
        jr nz,px_1
        ld hl,s_basic
        call strcpy
px_1:   pop hl                  ; [FOLDER\]PROG.EXT
        ld a,(odir)
        call mkpath
        ld hl,s_magprog
        ld de,envbuf
        ld c,D_SENV
        call dos
        ld hl,s_magret        ; MAGRET = MAG
        ld de,s_mag
        ld c,D_SENV
        call dos
        call px_pos
        ld hl,s_magpos
        ld de,envbuf
        ld c,D_SENV
        call dos
        jp doexit
        endif
px_write: ex de,hl                ; writes envbuf..DE to file HL
        push de
        ld de,envbuf
        or a
        sbc hl,de
        ld b,h
        ld c,l
        pop hl
        jp wfile

; position of the visible page -> resart, respg, resoff, rescm
savepos:
        ld a,(curart)
        ld (resart),a
        call herepos
        ld a,(lnkdep)           ; inside a link: the position of the
        or a                    ; article of the contents (1st frame)
        ret z
        ld hl,frames+13
        ld a,(hl)
        ld (respg),a
        inc hl
        ld a,(hl)
        ld (rescm),a
        ld hl,(frames+77)
        ld (resoff),hl
        ret
herepos:                        ; page on screen -> respg, resoff, rescm
        ld a,(pg)
        ld (respg),a
        call pgptr
        ld e,(hl)
        inc hl
        ld d,(hl)
        ld (resoff),de
        call pcmptr
        ld a,(hl)
        ld (rescm),a
        ret

;---------------------------------------------------------------------
;  BOOKMARK (@MARCADOR in MENU.TXT): BOOKMARK.DAT keeps the article
;  and the page of the last reading, as MAGPOS plus the file name:
;      article page position code columns NAME
;  It is written when leaving an article (only if it changed) and
;  read when the magazine starts.
;---------------------------------------------------------------------
bmsave: ld a,(lnkdep)           ; leaving a link: not the bookmark
        or a
        ret nz
        ld a,(bmon)
        or a
        ret z
        call savepos
        call px_pos             ; envbuf = numbers (30 characters)
        ld a,(curart)
        push de
        call entabs             ; HL = entry: name of the file
        pop de
        call strcpy
        push de
        ld hl,envbuf            ; same as the last one: nothing to do
        ld de,bmlast
        call streq
        pop de
        ret z
        push de
        ld de,bmlast
        call strcpy
        pop de
        ld hl,fn_bookmark
        call px_write
        ret z
        xor a                   ; could not write (write-protected
        ld (bmon),a             ; disk...): stop trying
        ret

; Carry + A = article of the bookmark (respg, resoff... set)
bmload: ld a,(bmon)
        or a
        ret z
        ld de,fn_bookmark
        call rdpos
        ret nz
        ld hl,envbuf
        ld de,bmlast
        call strcpy
        jp rparse

; reads file DE into envbuf (ASCIIZ). NZ = it does not exist
rdpos:  ld a,1
        ld c,D_OPEN
        call dos
        or a
        ret nz
        push bc
        ld de,envbuf
        ld hl,79
        ld c,D_READ
        call dos
        ld de,envbuf
        add hl,de
        ld (hl),0
        pop bc
        ld c,D_CLOSE
        call dos
        xor a
        ret

        if V_DOS1 = 0
; DOS 2: writes a file: HL = name, DE = data, BC = bytes. NZ = error.
; A disk error (write-protected disk...) aborts through dskerr2 and
; abortrt, which goes back to the contents (ab_wr).
wfile:  push de
        push bc
        ex de,hl
        ld a,0FFh
        ld (whand),a
        ld (wflag),a
        xor a                   ; read/write, normal attributes
        ld b,a
        ld c,D_CREATE
        call dos
        pop hl                  ; bytes
        pop de                  ; data
        or a
        jr nz,wf_x
        ld a,b
        ld (whand),a
        ld c,D_WRITE
        call dos
        push af
        ld a,(whand)
        ld b,a
        ld c,D_CLOSE
        call dos
        pop bc
        or b
wf_x:   ld b,a
        xor a
        ld (wflag),a
        ld a,b
        or a
        ret

dskerr2:                        ; DOS 2 disk error routine
        ld a,(wflag)
        or a
        ret z                   ; A = 0: the usual system handling
        ld a,1                  ; writing the bookmark: abort
        ret

ab_wr:  ld sp,(stk0)            ; aborted write: back to the contents
        xor a
        ld (wflag),a
        ld (bmon),a
        ld a,(whand)
        ld b,a
        ld c,D_CLOSE
        call dos
        jp bm_back
        endif

px_pos: ld de,envbuf            ; MAGPOS = article page position code columns
        ld a,(resart)
        call putnuma
        ld a,(respg)
        call putnuma
        ld hl,(resoff)
        call putnum
        ld a,(rescm)
        call putnuma
        ld a,(ncols)
        call putnuma
        xor a
        ld (de),a
        ret
px_nob: ld hl,(p_nobat)           ; without MAG.BAT: warn in the footer
px_msg: push hl
        ld a,(vpage)
        call setwp
        call footbar
        ld hl,COL0X
        ld (cur_x),hl
        pop hl
        call drawstr
        call b_kilbuf
        call b_chget
        scf
        ret

; back from a program? Carry + A = article (respg = FFh: menu)
resume:
        if V_DOS1
        ld de,fn_magpos         ; DOS 1: MAGPOS.DAT
        call rdpos
        ret nz
        ld hl,fn_magpos         ; use only once
        call delfile
        else
        ld hl,s_magpos
        ld de,envbuf
        ld b,80
        ld c,D_GENV
        call dos
        or a
        ret nz
        ld a,(envbuf)
        or a
        ret z
        ld hl,s_magpos          ; use only once
        ld de,s_empty
        ld c,D_SENV
        call dos
        endif
rparse: ld a,1                  ; read the numbers from memory
        ld (srcmem),a
        xor a
        ld (pbflag),a
        ld hl,envbuf
        ld (mptr),hl
        call readnum
        ld a,l
        ld (resart),a
        call readnum
        ld a,l
        ld (respg),a
        call readnum
        ld (resoff),hl
        call readnum
        ld a,l
        ld (rescm),a
        call readnum
        ld a,l
        dec a
        cp 2
        jr nc,rt_1
        inc a
        ld (ncols),a
rt_1:   xor a
        ld (srcmem),a
        ld a,(resart)
        ld hl,nent
        cp (hl)
        ret nc                  ; invalid article: start at the cover
        scf
        ret

; copies string HL -> DE (DE ends at the final 0)
strcpy: ld a,(hl)
        ld (de),a
        or a
        ret z
        inc hl
        inc de
        jr strcpy

; decimal number (5 digits) + space at DE
putnuma:
        ld l,a
        ld h,0
putnum: ld bc,-10000
        call pn_d
        ld bc,-1000
        call pn_d
        ld bc,-100
        call pn_d
        ld bc,-10
        call pn_d
        ld a,l
        add a,'0'
        ld (de),a
        inc de
        ld a,' '
        ld (de),a
        inc de
        ret
pn_d:   ld a,'0'-1
pn_1:   inc a
        add hl,bc
        jr c,pn_1
        sbc hl,bc
        ld (de),a
        inc de
        ret

; HL = name. Z if it is a program (.COM .BAT .BAS)
isprog: call extof
        ret nz
        ld de,s_com
        call extcmp
        ret z
        ld de,s_bat
        call extcmp
        ret z
        jr isb_1
isbas:  call extof
        ret nz
isb_1:  ld de,s_bas
extcmp: push hl                 ; streqi advances HL: preserve it
        call streqi
        pop hl
        ret
extof:  ld a,(hl)               ; HL -> after the dot (Z) or NZ
        or a
        jr z,ex_no
        inc hl
        cp '.'
        ret z
        jr extof
ex_no:  inc a
        ret

; back to the menu theme
menutheme:
        ld hl,thememenu
        ld de,theme
        ld bc,THEMESZ
        ldir
; applies the theme palette and border to the VDP
applytheme:
        xor a
        ld (newpal),a
        ld a,(border)
        ld (RG7SAV),a
        ld c,7
        call wrvdp
setpal: ld hl,palette
        xor a
        di
        out (99h),a
        ld a,80h+16
        out (99h),a
        ei
        ld bc,209Ah
        otir
        ret

sethid: ld a,(vpage)            ; draw on the hidden page
        xor 1
        jp setwp

; draws the whole page A (header, text, footer)
; Carry=1 if it was interrupted by a key
renderp:
        ld (rpg),a
        xor a
        ld (aborted),a
        call arthead
        call render
        ld a,(aborted)
        or a
        scf
        ret nz
        ld a,(endflag)
        or a
        jr nz,rp_last
        ld a,(rpg)
        cp MAXPG-1
        jr nc,rp_last
        inc a
        push af
        call pgptr
        ld de,(nextpos)
        ld (hl),e
        inc hl
        ld (hl),d
        pop af
        ld e,a
        ld d,0
        ld hl,pagecm
        add hl,de
        ld a,(codem)
        ld (hl),a
        jr rp_ft
rp_last:
        ld a,(rpg)
        ld (lastpg),a
rp_ft:  call artfoot
        or a
        ret

arthead:
        call headbar
        ld hl,COL0X
        ld (cur_x),hl
        ld a,1
        ld (cur_y),a
        ld hl,(arttitle)
        jp drawcodes

artfoot:
        call footbar
        ld hl,COL0X
        ld (cur_x),hl
        ld hl,(p_page)
        call drawstr
        ld a,(rpg)
        inc a
        call drawnum
        ld a,(lastpg)
        ld b,a
        ld a,(rpg)
        cp b
        jr nz,af_1
        call advx
        ld hl,(p_end)
        call drawstr
af_1:   ld a,(wpage)            ; page with buttons: different help
        ld e,a
        ld d,0
        ld hl,nbtn
        add hl,de
        ld a,(hl)
        or a
        ld hl,214
        ld de,(p_arthelp)
        jr z,af_2
        ld hl,130
        ld de,(p_btnhelp)
af_2:   ld (cur_x),hl
        ex de,hl
        jp drawstr

;=====================================================================
;  PAGINATION ENGINE
;  Draws the page (pg) starting at pagepos[pg].
;  Output: endflag=1 if it reached the end of the text, else nextpos =
;         file position where the next page starts.
;=====================================================================
render: xor a
        ld (llen),a
        call render0
        jp lflush

; draws the accumulated line (lbuf) at once
lflush: ld a,(llen)
        or a
        ret z
        ld hl,(cur_x)
        push hl
        ld a,(cur_y)
        push af
        ld hl,(lx)
        ld (cur_x),hl
        ld a,(ly)
        ld (cur_y),a
        ld hl,lbuf
        ld a,(llen)
        ld b,a
        call drawword
        xor a
        ld (llen),a
        pop af
        ld (cur_y),a
        pop hl
        ld (cur_x),hl
        ret

render0:
        ld b,13
        ld c,187
        ld a,(k_paper)
        call hbar
        call col_first
        xor a
        ld (titlem),a
        ld (endflag),a
        call normcol
        xor a
        ld (ctab),a
        ld a,(wpage)            ; no buttons on this VRAM page yet
        ld e,a
        ld d,0
        ld hl,nbtn
        add hl,de
        ld (hl),0
        ld a,(rpg)              ; does the page start inside a code block?
        ld e,a
        ld hl,pagecm
        add hl,de
        ld a,(hl)
        ld (codem),a
        or a
        jr z,r0_1
        ld a,E_CODE
        call usecolor
        call titlebar
r0_1:   ld a,(rpg)
        call pgptr
        ld e,(hl)
        inc hl
        ld d,(hl)
        ex de,hl
        call tseek
r_loop: ld a,(abortok)           ; pre-drawing: stop if there is a key
        or a
        jr z,r_go
        ld hl,(GETPNT)
        ld de,(PUTPNT)
        or a
        sbc hl,de
        jr nz,r_abo
        ld a,(JIFFY)            ; joystick: check once per frame
        ld hl,jiflast
        cp (hl)
        jr z,r_go
        ld (hl),a
        push bc
        call joyrd
        pop bc
        ld hl,joyant
        cp (hl)
        jr z,r_go               ; same (also when held)
        or a
        jr nz,r_abo             ; pressed something new
        ld (hl),a               ; released
        jr r_go
r_abo:  ld a,1
        ld (aborted),a
        ret
r_go:   ld a,(codem)
        or a
        jp nz,r_code
        call getch
        jp c,r_eof
        cp 0Ah
        jr z,r_nl
        cp ' '
        jr z,r_sp
        cp '@'
        jp nz,r_word
        ld a,(lstart)
        cp 2
        jp z,r_dir
        ld a,'@'
        jp r_word

; --- end of line (Enter in the TXT) ---
r_nl:   call lflush
        ld a,(titlem)
        or a
        jr z,r_nl1
        xor a
        ld (titlem),a
        call normcol
r_nl1:  ld a,(cur_y)        ; ignore empty lines at the top of the column
        cp TOP
        jr nz,r_nl2
        ld a,(lstart)
        or a
        jr nz,r_nl3
r_nl2:  call newline
        jr c,r_fullc
r_nl3:  ld a,2
        ld (lstart),a
        jp r_loop
r_fullc:
        call curpos
        ld (nextpos),hl
        ret

; --- space ---
r_sp:   ld a,(lstart)
        cp 1
        jp z,r_loop             ; start of a wrapped line: ignore
        ld hl,(cur_x)
        ld de,6
        add hl,de
        ld de,(colr)
        push hl
        or a
        sbc hl,de
        pop hl
        jr z,r_sp1
        jr nc,r_spw
r_sp1:  ld (cur_x),hl
        ld a,(llen)             ; space in the middle of the line
        or a
        jr z,r_sp2
        ld e,a
        inc a
        ld (llen),a
        ld d,0
        ld hl,lbuf
        add hl,de
        ld (hl),' '
r_sp2:  xor a
        ld (lstart),a
        jp r_loop
r_spw:  call newline
        jr c,r_fullc
        ld a,1
        ld (lstart),a
        jp r_loop

; --- word ---
r_word: ld hl,(chpos)
        ld (wpos),hl
        ld (wbuf),a
        ld a,1
        ld (wlen),a
rw_1:   ld a,(wlen)
        ld hl,wmax
        cp (hl)
        jr nc,rw_end
        call getch
        jr c,rw_term
        cp ' '+1
        jr c,rw_term
        ld e,a
        ld a,(wlen)
        ld c,a
        ld b,0
        ld hl,wbuf
        add hl,bc
        ld (hl),e
        inc a
        ld (wlen),a
        jr rw_1
rw_term:
        call ungetch
rw_end: ld a,(wlen)             ; width = wlen * 6
        ld l,a
        ld h,0
        add hl,hl
        ld d,h
        ld e,l
        add hl,hl
        add hl,de
        ld de,(cur_x)
        add hl,de
        ld de,(colr)
        or a
        sbc hl,de
        jr z,rw_fit
        jr c,rw_fit
        ld a,(lstart)           ; does not fit
        or a
        jr nz,rw_fit
        call newline
        jr c,rw_full
rw_fit: ld a,(llen)               ; add the word to the line
        or a
        jr nz,rwf_1
        ld hl,(cur_x)           ; first word: save the position
        ld (lx),hl
        ld a,(cur_y)
        ld (ly),a
rwf_1:  ld a,(llen)
        ld e,a
        ld d,0
        ld hl,lbuf
        add hl,de
        ex de,hl
        ld hl,wbuf
        ld a,(wlen)
        ld c,a
        ld b,0
        ldir
        ld a,(llen)
        ld hl,wlen
        add a,(hl)
        ld (llen),a
        ld a,(wlen)
        call advn
        xor a
        ld (lstart),a
        jp r_loop
rw_full:
        ld hl,(wpos)
        ld (nextpos),hl
        ret

r_eof:  ld a,1
        ld (endflag),a
        ret

; --- @ commands ---
r_dir:  ld hl,(chpos)
        ld (dirpos),hl
        call getch              ; "@@" at the start = literal '@'
        jr c,r_d0
        cp '@'
        jr nz,r_d0
        ld hl,(dirpos)
        ld (chpos),hl
        jp r_word
r_d0:   call ungetch
        call readcmd
        ld hl,cmdbuf
        ld de,s_img
        call streq
        jp z,d_img
        ld de,s_imagem
        call streq
        jp z,d_img
        ld de,s_tit
        call streq
        jp z,d_title
        ld de,s_titulo
        call streq
        jp z,d_title
        ld de,s_col
        call streq
        jp z,d_col
        ld de,s_coluna
        call streq
        jp z,d_col
        ld de,s_pag
        call streq
        jp z,d_page
        ld de,s_pagina
        call streq
        jp z,d_page
        ld de,s_codigo
        call streq
        jp z,d_cod
        ld de,s_code
        call streq
        jp z,d_cod
        ld de,s_botao
        call streq
        jp z,d_btn
        ld de,s_programa
        call streq
        jp z,d_btn
        ld de,s_link
        call streq
        jp z,d_btn
        call skipline           ; unknown = comment
        jp r_loop

; --- @CODIGO ... @FIM: lines as they are, without joining words ---
d_cod:  call skipline
        ld a,1
        ld (codem),a
        xor a
        ld (ctab),a
        ld a,E_CODE
        call usecolor
        call titlebar
        ld a,2
        ld (lstart),a
        jp r_loop

d_end:  call skipline
        call lflush
        xor a
        ld (codem),a
        call normcol
        call titlebar           ; clear the band of the @FIM line
        ld a,2
        ld (lstart),a
        jp r_loop

r_code: call getch
        jp c,r_eof
        cp 0Ah
        jp z,r_nl
        cp '@'
        jr nz,rk_ch
        ld a,(lstart)           ; '@' at the start of the line: is it @FIM?
        cp 2
        ld a,'@'
        jr nz,rk_ch
        ld hl,(chpos)
        ld (dirpos),hl
        call readcmd
        ld hl,cmdbuf
        ld de,s_fimcmd
        call streq
        jr z,d_end
        ld hl,(dirpos)          ; no: the '@' is part of the code
        call tseek
        xor a
        ld (lstart),a
        jp r_loop
rk_ch:  cp 09h
        jr nz,rk_c1
        ld hl,(cur_x)           ; TAB: spaces up to the next column
        ld de,(colx)            ; multiple of 4 characters
        or a
        sbc hl,de
        ld b,0
        ld de,6
rk_t1:  or a
        sbc hl,de
        jr c,rk_t2
        inc b
        jr rk_t1
rk_t2:  ld a,b
        and 3
        cpl
        add a,4
        ld (ctab),a             ; spaces still missing after this one
        ld a,' '
rk_c1:  ld (wbuf),a
        ld hl,(chpos)
        ld (wpos),hl
rk_c2:  ld hl,(cur_x)           ; fits on the line?
        ld de,6
        add hl,de
        ld de,(colr)
        or a
        sbc hl,de
        jr z,rk_fit
        jr c,rk_fit
        call newline            ; long line: continues on the next one
        jr nc,rk_fit
        ld hl,(wpos)
        ld (nextpos),hl
        ret
rk_fit: ld a,(llen)
        or a
        jr nz,rk_f1
        ld hl,(cur_x)
        ld (lx),hl
        ld a,(cur_y)
        ld (ly),a
        xor a
rk_f1:  ld e,a
        ld d,0
        ld hl,lbuf
        add hl,de
        ld a,(wbuf)
        ld (hl),a
        ld hl,llen
        inc (hl)
        call advx
        xor a
        ld (lstart),a
        ld a,(ctab)
        or a
        jp z,r_loop
        dec a
        ld (ctab),a
        jr rk_c2

; --- @BOTAO PROGRAM.COM Button text ---
d_btn:  ld a,(artdir)
        call readfname
        call curpos
        push hl                 ; text position (to redraw)
        ld hl,wbuf
        ld b,34
        call readcodes
        pop de
        ld a,2
        ld (lstart),a
        ld a,(fnbuf)
        or a
        jp z,r_loop
        ld a,(wpage)            ; register the button of this VRAM page
        ld c,a
        ld b,0
        ld hl,nbtn
        add hl,bc
        ld a,(hl)
        cp MAXBTN
        jp nc,r_loop            ; too many buttons: ignore
        inc (hl)
        push af
        call btptr
        push hl
        push de
        ex de,hl
        ld hl,fnbuf
        ld bc,13
        ldir
        ex de,hl
        ld de,(colx)
        ld (hl),e
        inc hl
        ld (hl),d
        inc hl
        ld a,(cur_y)
        ld (hl),a
        inc hl
        pop de
        ld (hl),e
        inc hl
        ld (hl),d
        inc hl
        ld a,(fdir)             ; folder of the program
        ld (hl),a
        pop hl
        call btlabel
        pop af
        ld c,0
        call drawbtn
        ld a,(cur_y)
        add a,LINEH+3
        ld (cur_y),a
        ld hl,(colx)
        ld (cur_x),hl
        call normcol
        ld a,(cur_y)
        cp MAXY+1
        jp c,r_loop
        call nextcol
        jp c,r_fullc
        jp r_loop

d_page:  call skipline
        ld a,(col)              ; page still empty? ignore
        or a
        jr nz,d_pg1
        ld a,(cur_y)
        cp TOP
        jp z,r_loop
d_pg1:  jp r_fullc

d_col:  call skipline
        call nextcol
        jp c,r_fullc
        ld a,2
        ld (lstart),a
        jp r_loop

d_title:  ld a,(cur_y)            ; do not leave a title on the last line
        cp MAXY-LINEH+1
        jr c,d_t1
        call nextcol
        jr nc,d_t1
        ld hl,(dirpos)
        ld (nextpos),hl
        ret
d_t1:   ld a,E_TITLE
        call usecolor
        ld a,1
        ld (titlem),a
        ld (lstart),a
        call titlebar
        jp r_loop

; --- @IMG file ---
d_img:  call lflush
        ld a,(artdir)
        call readfname
        ld (odir),a
        call skipline
        ld ix,iobj
        ld hl,fnbuf
        xor a
        call oopen
        jp nz,di_nf
        ld ix,iobj              ; header: width, height
        ld de,ihdr
        ld hl,4
        call oread
        ld hl,(ihdr)
        inc hl
        srl h
        rr l
        ld (ibpr),hl            ; bytes per line
        ld a,h
        or l
        jr nz,di_w0
        ld ix,iobj
        call oclose
        jp di_nf
di_w0:
        ld a,(ihdr+3)
        or a
        ld a,(ihdr+2)
        jr z,di_h
        ld a,212
di_h:   ld (ih),a
di_fit: ld a,(cur_y)
        ld c,a
        ld a,(ih)
        add a,c
        jr c,di_nofit
        cp IMGBOT+1
        jr c,di_ok
di_nofit:
        ld a,(cur_y)
        cp TOP
        jr z,di_ok              ; wider than the column: crop
        call nextcol
        jr nc,di_fit
        ld ix,iobj
        call oclose
        ld hl,(dirpos)
        ld (nextpos),hl
        ret
di_ok:  ld a,(cur_y)            ; drawn height = min(h, 200-y)
        ld c,a
        ld a,IMGBOT
        sub c
        ld b,a
        ld a,(ih)
        cp b
        jr c,di_h2
        ld a,b
di_h2:  ld (ihd),a
        ; drawn width = min(bpr, column width/2)
        ld hl,(colr)
        ld de,(colx)
        or a
        sbc hl,de
        srl h
        rr l                    ; L = column bytes
        ld c,l
        ld hl,(ibpr)
        ld a,h
        or a
        ld a,c
        jr nz,di_w1
        ld a,l
        cp c
        jr c,di_w1
        ld a,c
di_w1:  ld (iwd),a              ; bytes to draw
        ld b,a                  ; x = colx/2 + (colbytes - iwd)/2
        ld a,c
        sub b
        srl a
        ld b,a
        ld hl,(colx)
        srl h
        rr l
        ld a,l
        add a,b
        ld (ixb),a
        call imgblit
        jr di_done

; sends the picture opened in iobj to VRAM:
;   ibpr = bytes per line in the file, ihd = lines, iwd = bytes per
;   line drawn, ixb = x byte, cur_y = y (advances)
imgblit:
        ; lines per block = IBUFSZ / bpr
        ld hl,IBUFSZ
        ld de,(ibpr)
        ld b,0
di_dv:  or a
        sbc hl,de
        jr c,di_dv2
        inc b
        jr di_dv
di_dv2: ld a,b
        ld (irpc),a
di_blk: ld a,(ihd)              ; n = min(remaining, irpc)
        or a
        ret z
        ld b,a
        ld a,(irpc)
        cp b
        jr c,di_n
        ld a,b
di_n:   ld (in_),a
        ld b,a                  ; HL = n * bpr
        ld hl,0
        ld de,(ibpr)
di_mul: add hl,de
        djnz di_mul
        ld ix,iobj
        ld de,ibuf
        call oread
        ld hl,ibuf
        ld (iptr),hl
        ld a,(in_)
        ld b,a
di_row: push bc
        ld a,(cur_y)
        ld h,a
        ld a,(ixb)
        ld l,a
        call setwrt
        ld hl,(iptr)
        ld a,(iwd)
        ld c,a
        ld b,0
        or a
        jr nz,di_vo
        inc b                   ; iwd = 0: 256 bytes (full screen)
di_vo:  call vout
        ld hl,(iptr)
        ld de,(ibpr)
        add hl,de
        ld (iptr),hl
        ld hl,cur_y
        inc (hl)
        pop bc
        djnz di_row
        ld a,(in_)
        ld b,a
        ld a,(ihd)
        sub b
        ld (ihd),a
        jr di_blk
di_done:
        ld ix,iobj
        call oclose
        ld a,(cur_y)
        add a,4
        ld (cur_y),a
        ld hl,(colx)
        ld (cur_x),hl
        ld a,2
        ld (lstart),a
        ld a,(cur_y)
        cp MAXY+1
        jp c,r_loop
        call nextcol
        jp c,r_fullc
        jp r_loop

di_nf:  ld a,E_WARN            ; image not found: [? NAME]
        call usecolor
        ld hl,s_noimg
        call drawstr
        ld hl,fnbuf
        call drawascii
        ld a,']'
        call drawch
        call advx
        call normcol
        call newline
        jp c,r_fullc
        ld a,2
        ld (lstart),a
        jp r_loop

; --- columns and lines ---
col_first:
        xor a
        ld (col),a
        ld hl,COL0X
        ld (colx),hl
        ld (cur_x),hl
        ld a,(ncols)
        dec a
        ld hl,COL0X+COLW1
        ld b,COLW1/6
        jr z,cf_1
        ld hl,COL0X+COLW2
        ld b,COLW2/6
cf_1:   ld (colr),hl
        ld a,b
        ld (wmax),a
        ld a,TOP
        ld (cur_y),a
        ld a,2
        ld (lstart),a
        ret

; Carry=1 if the page is over
nextcol:
        call lflush
        ld a,(ncols)
        dec a
        scf
        ret z
        ld a,(col)
        or a
        scf
        ret nz
        inc a
        ld (col),a
        ld hl,COL1X
        ld (colx),hl
        ld (cur_x),hl
        ld hl,COL1X+COLW2
        ld (colr),hl
        ld a,TOP
        ld (cur_y),a
        ld a,1
        ld (lstart),a
        or a
        ret

newline:
        call lflush
        ld hl,(colx)
        ld (cur_x),hl
        ld a,(cur_y)
        add a,LINEH
        ld (cur_y),a
        cp MAXY+1
        jr c,nl_ok
        call nextcol
        ret c
nl_ok:  ld a,(titlem)             ; title or code: colored band
        ld hl,codem
        or (hl)
        ret z
        call titlebar
        or a
        ret

titlebar:                       ; colored band of the title line
        ld hl,(colr)
        ld de,(colx)
        or a
        sbc hl,de
        ex de,hl                ; DE = width, HL = x
        ld a,(cur_y)
        ld b,a
        ld c,LINEH
        ld a,(bg)
        jp rect

normcol:
        ld a,E_TEXT
usecolor: call elcolors              ; A = element: applies ink and background
        jp setcol

; A = element -> A = ink, B = background (INHERIT = TEXT background)
elcolors:  add a,a
        ld e,a
        ld d,0
        ld hl,colors
        add hl,de
        ld a,(hl)
        inc hl
        ld b,(hl)
        ld c,a
        ld a,b
        inc a
        ld a,c
        ret nz
        ld hl,k_paper
        ld b,(hl)
        ret

;=====================================================================
;  TEXT READING: commands, names, lines
;=====================================================================
readcmd:                        ; reads the word after '@' into cmdbuf (uppercase)
        xor a
        ld (cmdbuf),a
        ld (cnt),a
rc_1:   call getch
        jr c,rc_e
        cp ' '+1
        jr c,rc_e
        call noaccent
        call upcase
        ld e,a
        ld a,(cnt)
        cp 9                    ; up to 9 letters (9 is enough for every command)
        jr nc,rc_1
        ld c,a
        ld b,0
        ld hl,cmdbuf
        add hl,bc
        ld (hl),e
        inc hl
        ld (hl),0
        inc a
        ld (cnt),a
        jr rc_1
rc_e:   jp ungetch

; reads a path (FOLDER\NAME.EXT, accepts / and ..) relative to folder A.
; Out: fnbuf = name (8.3), A = (fdir) = folder number.
readfname:
        push af
        call readpath
        pop af
splitp: ld (fdir),a             ; A = base folder
        ld hl,wbuf              ; DE = last \
        ld de,0
sp_1:   ld a,(hl)
        or a
        jr z,sp_2
        cp 5Ch
        jr nz,sp_1n
        ld d,h
        ld e,l
sp_1n:  inc hl
        jr sp_1
sp_2:   ld a,d
        or e
        ld hl,wbuf
        jr z,setname            ; no folder: name only
        push de
        ex de,hl
        inc hl
        call setname
        pop de
        ld hl,wbuf
        or a
        sbc hl,de
        jr z,sp_root            ; \NAME: file in the magazine folder
        xor a
        ld (de),a               ; wbuf = folder part
        ld de,pathbuf           ; builds the full folder in pathbuf
        ld hl,wbuf
        ld a,(hl)
        cp 5Ch
        jr nz,sp_rel
        inc hl                  ; \FOLDER: starting at the magazine folder
        jr sp_cp
sp_rel: ld a,(fdir)
        or a
        jr z,sp_cp
        inc a
        jr z,sp_bad             ; invalid base folder
        dec a
        push hl
        call dirptr
        call strcpy
        ld a,5Ch
        ld (de),a
        inc de
        pop hl
sp_cp:  call strcpy
        ld hl,pathbuf
        call regdir
        jr sp_inv
sp_root:xor a
        jr sp_inv
sp_bad: ld a,0FFh
sp_inv: ld (fdir),a
        ret
setname:                        ; HL -> fnbuf (up to 12 characters)
        ld de,fnbuf
        ld b,12
sn_1:   ld a,(hl)
        ld (de),a
        or a
        jr z,sn_2
        inc hl
        inc de
        djnz sn_1
        xor a
        ld (de),a
sn_2:   ld a,(fdir)
        ret

; reads a path into wbuf (up to PTHMAX characters, / becomes \)
readpath:
        xor a
        ld (wbuf),a
        ld (cnt),a
rp_sp:  call getch
        jr c,rp_e
        cp ' '
        jr z,rp_sp
rp_1:   cp ' '+1
        jr c,rp_e
        cp 80h
        jr nc,rp_n
        cp '/'
        jr nz,rp_2
        ld a,5Ch
rp_2:   ld e,a
        ld a,(cnt)
        cp PTHMAX
        jr nc,rp_n
        ld c,a
        ld b,0
        ld hl,wbuf
        add hl,bc
        ld (hl),e
        inc hl
        ld (hl),0
        inc a
        ld (cnt),a
rp_n:   call getch
        jr nc,rp_1
rp_e:   jp ungetch

; HL = path of a folder -> A = number (FFh = table full/too long)
regdir: ld a,(hl)
        or a
        ret z                   ; "" = magazine folder
        push hl
        ld b,0
rg_l:   ld a,(hl)
        or a
        jr z,rg_l2
        inc hl
        inc b
        jr rg_l
rg_l2:  pop hl
        ld a,b
        cp DIRLEN
        jr nc,rg_x
        ld c,1
rg_s:   ld a,(ndir)
        cp c
        jr z,rg_new
        ld a,c
        push hl
        call dirptr
        ex de,hl
        pop hl
        push bc                 ; streqi uses C
        push hl
        call streqi
        pop hl
        pop bc
        ld a,c
        ret z
        inc c
        jr rg_s
rg_new: cp MAXDIR
        jr nc,rg_x
        push bc
        push hl
        call dirptr
        ex de,hl                ; DE = new entry
        pop hl                  ; HL = name
        call strcpy
        pop bc
        ld hl,ndir
        inc (hl)
        ld a,c
        ret
rg_x:   ld a,0FFh
        ret

; A = folder -> HL = dirtab + A*24 (preserves DE)
dirptr: push de
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        ld d,h
        ld e,l
        add hl,hl
        add hl,de
        ld de,dirtab
        add hl,de
        pop de
        ret

; DE = destination, A = folder, HL = name -> [folder\]name (DE at the final 0)
mkpath: push hl
        or a
        jr z,mp_n
        cp 0FFh
        jr nz,mp_d
        ld hl,s_inval           ; invalid folder: DOS refuses it
        jr mp_c
mp_d:   call dirptr
mp_c:   call strcpy
        ld a,5Ch
        ld (de),a
        inc de
mp_n:   pop hl
        jp strcpy

; path of (odir, onm) in pathbuf -> DE
opath:  ld hl,(onm)
        ld de,pathbuf
        ld a,(odir)
        call mkpath
        ld de,pathbuf
        ret

; reads codes (decoded text) up to the end of the line
; HL = destination, B = maximum. Ignores leading spaces.
readcodes:
        ld (wptr),hl
        ld (hl),0
        ld a,b
        ld (cnt),a
rl_sp:  call getch
        ret c
        cp 0Ah
        ret z
        cp ' '
        jr z,rl_sp
rl_1:   ld e,a
        ld a,(cnt)
        or a
        jr z,rl_n
        dec a
        ld (cnt),a
        ld hl,(wptr)
        ld (hl),e
        inc hl
        ld (hl),0
        ld (wptr),hl
rl_n:   call getch
        ret c
        cp 0Ah
        ret z
        jr rl_1

skipline:                       ; consumes up to the end of the line
        call getch
        jr c,sk_e
        cp 0Ah
        ret z
        jr skipline
sk_e:   jp ungetch

;=====================================================================
;  UTF-8 DECODER  (falls back to Latin-1 / Windows-1252)
;  getch: A = internal code, Carry = end of file
;    0Ah = end of line, 20h-7Eh = ASCII, 80h-C1h = extra glyphs
;=====================================================================
getch:  ld a,(pbflag)
        or a
        jr z,gc_0
        xor a
        ld (pbflag),a
        ld hl,(pbpos)
        ld (chpos),hl
        ld a,(pbch)
        or a
        ret nz
        scf
        ret
gc_0:   call tpos
        ld (chpos),hl
        call rawget
        ret c
        cp 1Ah                  ; Ctrl+Z = end
        jr z,gc_eof
        cp 0Ah
        ret z
        cp 09h
        jr nz,gc_1
        ld a,(codem)            ; inside a code block the TAB is kept
        or a
        ld a,09h
        ret nz
        ld a,' '
        or a
        ret
gc_1:   cp 20h
        jr c,gc_0               ; CR and other control codes: ignore
        cp 7Fh
        jr z,gc_0
        jr nc,gc_mb
        or a
        ret
gc_eof: xor a
        scf
        ret
gc_mb:  ld (lead),a
        cp 0C2h
        jr c,gc_lat
        cp 0E0h
        jr c,gc_2
        cp 0F0h
        jr c,gc_3
        cp 0F5h
        jr nc,gc_lat
        call iscont             ; 4 bytes (emoji etc.): skip and show ?
        jr nz,gc_lat
        ld b,3
gc_4:   push bc
        call iscont
        jr nz,gc_4e
        call rawget
        pop bc
        djnz gc_4
        jr gc_q
gc_4e:  pop bc
gc_q:   ld a,'?'
        or a
        ret
gc_2:   call iscont
        jr nz,gc_lat
        call rawget
        and 3Fh
        ld c,a
        ld a,(lead)
        and 1Fh
        ld b,a
        srl a
        srl a
        ld d,a
        ld a,b
        rrca
        rrca
        and 0C0h
        or c
        ld e,a
        jr gc_map
gc_3:   call iscont
        jr nz,gc_lat
        call rawget
        and 3Fh
        ld (cont1),a
        call iscont
        jr nz,gc_q
        call rawget
        and 3Fh
        ld c,a
        ld a,(lead)
        and 0Fh
        rlca
        rlca
        rlca
        rlca
        ld b,a
        ld a,(cont1)
        srl a
        srl a
        or b
        ld d,a
        ld a,(cont1)
        rrca
        rrca
        and 0C0h
        or c
        ld e,a
        jr gc_map
gc_lat: ld a,(lead)             ; lone byte: Latin-1 / CP1252
        cp 0A0h
        jr c,gc_cp
        ld d,0
        ld e,a
        jr gc_map
gc_cp:  ld b,a
        ld hl,cp1252
gc_cl:  ld a,(hl)
        or a
        jr z,gc_q
        inc hl
        cp b
        jr z,gc_cf
        inc hl
        inc hl
        jr gc_cl
gc_cf:  ld e,(hl)
        inc hl
        ld d,(hl)
gc_map: ld a,d
        or a
        jr nz,gc_m1
        ld a,e
        cp 80h
        jr nc,gc_m1
        cp 20h
        jp c,gc_0
        or a
        ret
gc_m1:  call unimap
        cp 1
        jp z,gc_0               ; BOM, soft hyphen...: ignore
        or a
        ret

iscont: call rawpeek            ; Z if the next byte is 10xxxxxx
        jr c,ic_no
        and 0C0h
        cp 80h
        ret
ic_no:  ld a,1
        or a
        ret

; DE = Unicode codepoint -> A = internal code
unimap: ld hl,unitab
um_1:   ld c,(hl)
        inc hl
        ld b,(hl)
        inc hl
        ld a,b
        or c
        jr z,um_nf
        ld a,c
        cp e
        jr nz,um_s
        ld a,b
        cp d
        jr nz,um_s
        ld a,(hl)
        ret
um_s:   inc hl
        jr um_1
um_nf:  ld a,'?'
        ret

ungetch:                        ; gives back character A (0 = end)
        ld (pbch),a
        ld hl,(chpos)
        ld (pbpos),hl
        ld a,1
        ld (pbflag),a
        ret

curpos: ld a,(pbflag)           ; HL = position of the next character
        or a
        jr z,tpos
        ld hl,(pbpos)
        ret

; --- byte source: file (tget) or memory (mptr) ---
rawget: ld a,(srcmem)
        or a
        jp z,tget
        ld hl,(mptr)
        ld a,(hl)
        or a
        scf
        ret z
        inc hl
        ld (mptr),hl
        or a
        ret
rawpeek:
        ld a,(srcmem)
        or a
        jp z,tpeek
        ld hl,(mptr)
        ld a,(hl)
        or a
        scf
        ret z
        or a
        ret

;=====================================================================
;  BUFFERED TEXT FILE (512 bytes) - object tobj
;=====================================================================
tseek:  ld (tbase),hl
        ld ix,tobj
        call oseek
        ld hl,0
        ld (tidx),hl
        ld (tlen),hl
        xor a
        ld (pbflag),a
        ret
tpos:   ld hl,(tbase)
        ld de,(tidx)
        add hl,de
        ret
tavail: ld hl,(tidx)
        ld de,(tlen)
        or a
        sbc hl,de
        jr c,ta_ok
        ld hl,(tbase)
        ld de,(tlen)
        add hl,de
        ld (tbase),hl
        ld hl,0
        ld (tidx),hl
        ld ix,tobj
        ld de,tbuf
        ld hl,512
        call oread
        ld (tlen),hl
        ld a,h
        or l
        scf
        ret z
ta_ok:  ld hl,(tidx)
        ld de,tbuf
        add hl,de
        or a
        ret
tget:   call tavail
        ret c
        ld a,(hl)
        ld hl,(tidx)
        inc hl
        ld (tidx),hl
        ret
tpeek:  call tavail
        ret c
        ld a,(hl)
        ret

;=====================================================================
;  FILES: read from the cache (mapped memory) or from disk (MSX-DOS 2)
;  IX = object (tobj or iobj)
;=====================================================================
; HL = name (ASCIIZ), A = 1 if the cache may be emptied. Z = open
oopen:  ld (mayfl),a
        ld (onm),hl
        ld (ix+O_TYPE),0
        ld a,(cachok)
        or a
        jr z,oo_disk
        call clook
        jr z,oo_hit
        call cload
        jr z,oo_hit
        cp 1
        jr nz,oo_disk           ; did not fit in the cache: use the disk
        or a                    ; does not exist: NZ (A=1)
        ret
oo_hit: ld de,13                ; HL = cache directory entry
        add hl,de
        ld a,(hl)
        ld (ix+O_START),a
        inc hl
        ld a,(hl)
        ld (ix+O_START+1),a
        inc hl
        ld a,(hl)
        ld (ix+O_START+2),a
        inc hl
        ld a,(hl)
        ld (ix+O_LEN),a
        inc hl
        ld a,(hl)
        ld (ix+O_LEN+1),a
        ld (ix+O_POS),0
        ld (ix+O_POS+1),0
        ld (ix+O_TYPE),2
        xor a
        ret
oo_disk:
        call opath
        ld a,1                  ; read only
        ld c,D_OPEN
        call dos
        or a
        ret nz
        ld (ix+O_HAND),b
        ld (ix+O_POS),0
        ld (ix+O_POS+1),0
        ld (ix+O_TYPE),1
        xor a
        ret

; DE = destination, HL = bytes. Out HL = bytes read
oread:  ld a,(ix+O_TYPE)
        cp 2
        jr z,or_c
        cp 1
        jr z,or_d
        ld hl,0                 ; object closed
        ret
or_d:   ld b,(ix+O_HAND)
        ld c,D_READ
        call dos
        or a
        ret z
        ld hl,0
        ret
or_c:   push de
        ex de,hl                ; DE = requested
        ld l,(ix+O_LEN)
        ld h,(ix+O_LEN+1)
        ld c,(ix+O_POS)
        ld b,(ix+O_POS+1)
        or a
        sbc hl,bc               ; HL = available
        push hl
        or a
        sbc hl,de
        pop hl
        jr c,or_1               ; available < requested
        ex de,hl
or_1:   ld (xcnt),hl
        ld (orn),hl
        pop de
        ld (xptr),de
        ld l,(ix+O_START)
        ld h,(ix+O_START+1)
        ld c,(ix+O_POS)
        ld b,(ix+O_POS+1)
        add hl,bc
        ld (caddr),hl
        ld a,(ix+O_START+2)
        adc a,0
        ld (caddr+2),a
        xor a
        ld (xdir),a
        push ix
        call cxfer
        pop ix
        ld hl,(orn)
        ld c,(ix+O_POS)
        ld b,(ix+O_POS+1)
        add hl,bc
        ld (ix+O_POS),l
        ld (ix+O_POS+1),h
        ld hl,(orn)
        ret

; HL = new position
oseek:  ld (ix+O_POS),l
        ld (ix+O_POS+1),h
        ld a,(ix+O_TYPE)
        cp 1
        ret nz
        ld de,0
        xor a
        ld b,(ix+O_HAND)
        ld c,D_SEEK
        jp dos

oclose: ld a,(ix+O_TYPE)
        ld (ix+O_TYPE),0
        cp 1
        ret nz
        ld b,(ix+O_HAND)
        ld c,D_CLOSE
        jp dos

;---------------------------------------------------------------------
;  FILE CACHE IN MAPPED MEMORY
;  Linear space of nseg x 16 KB; each file takes a contiguous
;  stretch. Segments appear one at a time in page 2 (8000h).
;---------------------------------------------------------------------
mapinit:
        xor a
        ld (cachok),a
        ld (nseg),a
        call cflush
        if V_DOS1
        ld hl,segtab            ; DOS 1 / 64 KB: the cache uses the RAM of
        ld (hl),80h             ; pages 2 (8000h) and 1 (4000h), free
        inc hl                  ; in the TPA. "Segment" = high byte of the
        ld (hl),40h             ; address.
        ld a,2
        ld (nseg),a
        ld hl,menutab           ; up to the tables at the end of page 1
        ld (psize),hl
        xor a
        ld (psize+2),a
        inc a
        ld (cachok),a
        ret
        else
        ld hl,0                 ; the stack must be in page 3,
        add hl,sp               ; because page 2 is the cache window
        ld a,h
        cp 0C0h
        ret c
        ld a,(HOKVLD)           ; extended BIOS present?
        rra
        ret nc
        xor a
        ld de,0402h             ; mapper support routines
        call EXTBIO
        or a
        ret z
        ld (maptab),hl
        ld de,27h               ; GET_P2
        add hl,de
        call jphl
        ld (p2orig),a
mi_lp:  ld a,(nseg)
        cp MAXSEG
        jr nc,mi_end
        xor a                   ; user segment
        ld b,a                  ; in the primary mapper
        ld hl,(maptab)          ; ALL_SEG
        call jphl
        jr c,mi_end
        ld e,a
        ld a,(nseg)
        ld c,a
        ld b,0
        ld hl,segtab
        add hl,bc
        ld (hl),e
        inc a
        ld (nseg),a
        jr mi_lp
mi_end: ld a,(nseg)
        or a
        ret z
        ld b,a                  ; psize = nseg * 4000h
        and 3
        rrca
        rrca
        ld (psize+1),a
        xor a
        ld (psize),a
        ld a,b
        srl a
        srl a
        ld (psize+2),a
        ld a,1
        ld (cachok),a
        ret

putp2:  push hl                 ; A = segment in page 2
        push de
        push bc
        ld hl,(maptab)
        ld de,24h               ; PUT_P2
        add hl,de
        call jphl
        pop bc
        pop de
        pop hl
        ret
        endif

cflush: xor a
        ld (cnum),a
        ld (cfree+2),a
        ld hl,0
        ld (cfree),hl
        ret

; looks for (onm) in the cache. Z + HL = entry
clook:  ld a,(cnum)
        or a
        jr z,ck_no
        ld b,a
        ld hl,cdir
ck_lp:  push bc
        push hl
        ld de,(onm)
        call streqi
        pop hl
        pop bc
        jr nz,ck_nx
        push hl                 ; same name: is it from the same folder?
        ld de,18
        add hl,de
        ld a,(odir)
        cp (hl)
        pop hl
        ret z
ck_nx:  ld de,CE_SIZE
        add hl,de
        djnz ck_lp
ck_no:  or 1
        ret

; loads (onm) into the cache. Z + HL = entry.
; NZ: A=1 file does not exist, A=2 did not fit
cload:  call opath
        ld a,1
        ld c,D_OPEN
        call dos
        or a
        ld a,1
        ret nz
        ld a,b
        ld (chand),a
        ld a,2                  ; size: SEEK to the end
        ld hl,0
        ld de,0
        call cseek
        ld a,d
        or e
        jp nz,cl_big
        ld (csize),hl
        xor a
        ld hl,0
        ld de,0
        call cseek
        ld a,(cnum)
        cp MAXCE
        jr nc,cl_full
        call cfits
        jr nc,cl_ok
cl_full:
        ld a,(mayfl)
        or a
        jp z,cl_big
        call cflush             ; make room: empty the cache
        call cfits
        jp c,cl_big
cl_ok:  ld a,(cnum)             ; entry = cdir + cnum*19
        ld l,a
        ld h,0
        ld d,h
        ld e,l
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,de
        add hl,hl
        add hl,de
        push hl
        ld de,cdir+18           ; folder
        add hl,de
        ld a,(odir)
        ld (hl),a
        pop hl
        ld de,cdir
        add hl,de
        ld (centry),hl
        ex de,hl
        ld hl,(onm)
        ld b,12
cl_nm:  ld a,(hl)
        call upcase
        ld (de),a
        or a
        jr z,cl_nm2
        inc hl
        inc de
        djnz cl_nm
        xor a
        ld (de),a
cl_nm2: ld hl,(centry)
        ld de,13
        add hl,de
        ld a,(cfree)
        ld (hl),a
        inc hl
        ld a,(cfree+1)
        ld (hl),a
        inc hl
        ld a,(cfree+2)
        ld (hl),a
        inc hl
        ld a,(csize)
        ld (hl),a
        inc hl
        ld a,(csize+1)
        ld (hl),a
        ld hl,(cfree)
        ld (caddr),hl
        ld a,(cfree+2)
        ld (caddr+2),a
        ld hl,(csize)
        ld (crem),hl
cl_rd:  ld hl,(crem)            ; read in blocks of IBUFSZ
        ld a,h
        or l
        jr z,cl_done
        ld de,IBUFSZ
        push hl
        or a
        sbc hl,de
        pop hl
        jr c,cl_n
        ex de,hl
cl_n:   ld a,(chand)
        ld b,a
        ld de,ibuf
        ld c,D_READ
        call dos
        or a
        jr nz,cl_err
        ld a,h
        or l
        jr z,cl_err
        ld (xcnt),hl
        ex de,hl
        ld hl,(crem)
        or a
        sbc hl,de
        ld (crem),hl
        ld hl,ibuf
        ld (xptr),hl
        ld a,1
        ld (xdir),a
        call cxfer
        jr cl_rd
cl_done:
        call cclose
        ld hl,(cfree)
        ld de,(csize)
        add hl,de
        ld (cfree),hl
        ld a,(cfree+2)
        adc a,0
        ld (cfree+2),a
        ld hl,cnum
        inc (hl)
        ld hl,(centry)
        xor a
        ret
cl_err:
cl_big: call cclose
        ld a,2
        or a
        ret

cclose: ld a,(chand)
        ld b,a
        ld c,D_CLOSE
        jp dos

cseek:  push af                 ; A = method, DE:HL = offset
        ld a,(chand)
        ld b,a
        pop af
        ld c,D_SEEK
        jp dos

; Carry = (cfree + csize) > psize
cfits:  ld hl,(cfree)
        ld de,(csize)
        add hl,de
        ld a,(cfree+2)
        adc a,0
        ld b,a
        ex de,hl
        ld hl,(psize)
        or a
        sbc hl,de
        ld a,(psize+2)
        sbc a,b
        ret

; copies xcnt bytes between RAM (xptr) and the cache (caddr)
; xdir = 0: cache -> RAM ; xdir = 1: RAM -> cache
cxfer:  ld hl,(xcnt)
        ld a,h
        or l
        jr z,cx_end
        ld a,(caddr+1)          ; segment = caddr >> 14
        rlca
        rlca
        and 3
        ld c,a
        ld a,(caddr+2)
        add a,a
        add a,a
        or c
        ld e,a
        ld d,0
        ld hl,segtab
        add hl,de
        ld a,(hl)
        if V_DOS1
        ld (cxbase),a
        else
        call putp2
        endif
        ld a,(caddr+1)          ; DE = offset in the segment
        and 3Fh
        ld d,a
        ld a,(caddr)
        ld e,a
        ld hl,4000h
        or a
        sbc hl,de               ; HL = room up to the end of the segment
        ld bc,(xcnt)
        push hl
        or a
        sbc hl,bc
        pop hl
        jr c,cx_1
        ld h,b
        ld l,c
cx_1:   ld (xchunk),hl
        if V_DOS1
        ld a,(cxbase)
        ld h,a
        ld l,0
        else
        ld hl,8000h
        endif
        add hl,de
        ld bc,(xchunk)
        ld a,(xdir)
        or a
        jr nz,cx_w
        ld de,(xptr)
        ldir
        ld (xptr),de
        jr cx_nx
cx_w:   ex de,hl
        ld hl,(xptr)
        ldir
        ld (xptr),hl
cx_nx:  ld hl,(xcnt)
        ld bc,(xchunk)
        or a
        sbc hl,bc
        ld (xcnt),hl
        ld hl,(caddr)
        add hl,bc
        ld (caddr),hl
        jr nc,cxfer
        ld hl,caddr+2
        inc (hl)
        jp cxfer
cx_end:
        if V_DOS1
        ret
        else
        ld a,(p2orig)           ; gives back the original page 2
        jp putp2
        endif

; accented letter (glyphs 80h-AFh) -> letter without accent
noaccent:
        cp 80h
        ret c
        cp 0B0h
        ret nc
        push hl
        push de
        sub 80h
        add a,a
        ld e,a
        ld d,0
        ld hl,xgtab
        add hl,de
        ld a,(hl)
        pop de
        pop hl
        ret

upcase: cp 'a'
        ret c
        cp 'z'+1
        ret nc
        sub 20h
        ret

; compares (HL) and (DE) ignoring case. Z = equal
streqi: ld a,(de)
        call upcase
        ld c,a
        ld a,(hl)
        call upcase
        cp c
        ret nz
        or a
        ret z
        inc hl
        inc de
        jr streqi

;=====================================================================
;  VDP
;=====================================================================
wrvdp:  di                      ; A = value, C = register
        out (99h),a
        ld a,c
        or 80h
        out (99h),a
        ei
        ret

; HL = VRAM address (0-FFFFh) in page wpage, for writing
setwrt: ld a,(wp4)               ; + VRAM page (A16)
        ld c,a
        ld a,h
        rlca
        rlca
        and 03h
        or c
        di
        out (99h),a
        ld a,8Eh
        out (99h),a
        ld a,l
        out (99h),a
        ld a,h
        and 3Fh
        or 40h
        out (99h),a
        ei
        ret

; sends BC bytes from HL to VRAM
vout:   ld a,b
        or c
        ret z
        ld e,b                  ; E = blocks of 256
        ld b,c                  ; B = remainder
        ld a,c
        or a
        jr z,vo_0
        inc e
vo_0:   ld c,98h
vo_1:   outi                    ; 26 cycles per byte
        jp nz,vo_1
        dec e
        jp nz,vo_1
        ret

vdpwait:                        ; waits for the end of a VDP command
        di
        ld a,2
        out (99h),a
        ld a,8Fh
        out (99h),a
vw_1:   in a,(99h)
        rra
        jr c,vw_1
        xor a
        out (99h),a
        ld a,8Fh
        out (99h),a
        ei
        ret

; filled rectangle (HMMV): HL=x, DE=width, B=y, C=height, A=color
rect:   ld (fr_x),hl
        ld (fr_w),de
        ld l,b
        push af
        ld a,(wpage)            ; DY = y + 256 * page
        ld h,a
        ld (fr_y),hl
        pop af
        ld l,c
        ld h,0
        ld (fr_h),hl
        and 0Fh
        ld b,a
        rlca
        rlca
        rlca
        rlca
        or b
        ld (fr_clr),a
        call vdpwait
        di
        ld a,36
        out (99h),a
        ld a,80h+17
        out (99h),a
        ld hl,fr_x
        ld bc,0B9Bh
        otir
        ei
        jp vdpwait

; full-width band: B=y, C=height, A=color
hbar:   push af
        push bc
        ld hl,0
        ld de,256
        call rect
        pop bc
        pop af
        ld hl,256
        ld de,256
        jp rect

cls:    ld b,0
        ld c,212
        ld a,(k_paper)
        jp hbar

headbar:
        ld a,E_HEAD
        call elcolors              ; A = ink, B = background
        push af
        push bc
        ld a,b
        ld b,0
        ld c,13
        jr fb_1

footbar:
        ld a,200
        ld (cur_y),a
        ld a,E_FOOT
        call elcolors
        push af
        push bc
        ld a,b
        ld b,200
        ld c,12
fb_1:   call hbar
        pop bc
        pop af
        jp setcol

; SCREEN 7 with the magazine palette
scr7:   ld a,7
        call b_chgmod
        xor a
        call r25
        call vdpinit
        call setpal
        xor a
        call setwp
        xor a
        jp showpg

setwp:  ld (wpage),a            ; A = VRAM page to draw on
        add a,a
        add a,a
        ld (wp4),a
        ret

showpg: ld (vpage),a            ; A = VRAM page shown (R#2)
        rrca
        rrca
        rrca
        or 1Fh
        ld (RG2SAV),a
        ld c,2
        jp wrvdp

vdpinit:
        ld a,(RG8SAV)           ; TP=1 (solid color 0), sprites off
        or 22h
        ld (RG8SAV),a
        ld c,8
        call wrvdp
        ld a,(RG9SAV)           ; 212 lines
        or 80h
        ld (RG9SAV),a
        ld c,9
        call wrvdp
        ld a,(border)            ; border color (@COR BORDA)
        ld (RG7SAV),a
        ld c,7
        jp wrvdp

;=====================================================================
;  TEXT ON SCREEN (SCREEN 7, 6x11 cell)
;=====================================================================
; A = ink, B = background
setcol: ld (fg),a
        ld a,b
        ld (bg),a
        rlca
        rlca
        rlca
        rlca
        ld c,a                  ; background << 4
        ld a,(fg)
        ld d,a
        rlca
        rlca
        rlca
        rlca
        ld e,a                  ; ink << 4
        ld hl,pairtab
        ld a,c
        or b
        ld (hl),a
        inc hl
        ld a,c
        or d
        ld (hl),a
        inc hl
        ld a,e
        or b
        ld (hl),a
        inc hl
        ld a,e
        or d
        ld (hl),a
        ld a,(fg)               ; same color as before? do not recompute
        ld b,a
        ld a,(bg)
        rlca
        rlca
        rlca
        rlca
        or b
        ld hl,expcor
        cp (hl)
        ret z
        ld (hl),a
        jp mkexp

; draws glyph A at (cur_x, cur_y) - does not advance
drawch: cp 21h
        ret c
        ld (chbuf),a
        ld hl,chbuf
        ld b,1
        jp drawword

; Draws B codes from (HL) at (cur_x, cur_y), without advancing.
; The font is kept in "planes": plane n (256 bytes, aligned) holds
; line n of all the glyphs, so (plane + code) is the byte itself.
; For each line that has dots in some letter, sets the VRAM address
; once and sends 3 bytes per letter through the color expansion table.
; The background must already be painted with the background color
; (empty lines are not written).
drawword:
        ld a,b
        or a
        ret z
        push ix
        ld (dwn),a
        ld (dwp),hl
        ex de,hl                ; DE = codes
        ld h,MASKPL/256         ; merges the masks of the used lines
        ld c,0
        xor a
        ld (wmask+1),a
dk_1:   ld a,(de)
        inc de
        ld l,a
        ld a,(hl)
        or c
        ld c,a
        inc h
        ld a,(wmask+1)
        or (hl)
        ld (wmask+1),a
        dec h
        djnz dk_1
        ld a,c
        ld (wmask),a
        ld hl,(cur_x)
        srl h
        rr l
        ld a,(cur_y)
        ld h,a
        ld (dwva),hl
        ld a,fplanes/256
        ld (dwpl),a
        ld a,LINEH
        ld (dwr),a
dw_r:   ld hl,(wmask)
        srl h
        rr l
        ld (wmask),hl
        jr nc,dw_s              ; empty line: skip
        ld hl,(dwva)
        call setwrt
        ld de,(dwp)
        ld a,(dwpl)
        ld b,a                  ; BC -> plane of the line
        ld h,exptab/256         ; HL -> expansion table
        ld a,(dwn)
        ld ixl,a
dw_o:   ld a,(de)
        inc de
        ld c,a
        ld a,(bc)
        and 0FCh
        ld l,a
        ld a,(hl)
        out (98h),a
        inc l
        ld a,(hl)
        nop                     ; respects the minimum VDP access time
        nop
        out (98h),a
        inc l
        ld a,(hl)
        nop
        nop
        out (98h),a
        dec ixl
        jr nz,dw_o
dw_s:   ld hl,dwva+1            ; next VRAM line
        inc (hl)
        ld hl,dwpl              ; next plane
        inc (hl)
        ld hl,dwr
        dec (hl)
        jr nz,dw_r
        pop ix
        ret

; HL = address of glyph A (13 bytes: 11 lines + mask)
gaddr:  sub 20h
        ld l,a
        ld h,0
        ld d,h
        ld e,l
        add hl,hl
        add hl,hl
        ld b,h
        ld c,l
        add hl,hl
        add hl,bc
        add hl,de
        ld de,fontram
        add hl,de
        ret

; cur_x += A * 6
advn:   ld l,a
        ld h,0
        add hl,hl
        ld d,h
        ld e,l
        add hl,hl
        add hl,de
        ld de,(cur_x)
        add hl,de
        ld (cur_x),hl
        ret

; expansion table: exptab[b] = 3 VRAM bytes for line b of the
; glyph (6 dots in bits 7-2) in the current colors
mkexp:  ld hl,exptab
        ld d,pairtab/256
me_1:   ld c,l
        ld a,c
        rlca
        rlca
        and 3
        ld e,a
        ld a,(de)
        ld (hl),a
        inc l
        ld a,c
        rrca
        rrca
        rrca
        rrca
        and 3
        ld e,a
        ld a,(de)
        ld (hl),a
        inc l
        ld a,c
        rrca
        rrca
        and 3
        ld e,a
        ld a,(de)
        ld (hl),a
        inc l
        inc l
        jr nz,me_1
        ret

advx:   ld hl,(cur_x)
        ld de,6
        add hl,de
        ld (cur_x),hl
        ret

; draws a string of internal codes (ending in 0)
drawcodes:
        push hl
        ld b,0
dcs_1:  ld a,(hl)
        or a
        jr z,dcs_2
        inc hl
        inc b
        jr dcs_1
dcs_2:  pop hl
        ld a,b
        or a
        ret z
        push bc
        call drawword
        pop bc
        ld a,b
        jp advn

; draws a plain ASCII string
drawascii:
        jr drawcodes

; draws a UTF-8 string from memory (ending in 0)
drawstr:
        ld (mptr),hl
        ld a,(pbflag)           ; preserves the state of the text reader
        push af
        ld a,(pbch)
        push af
        ld hl,(pbpos)
        push hl
        ld hl,(chpos)
        push hl
        xor a
        ld (pbflag),a
        inc a
        ld (srcmem),a
ds_1:   call getch
        jr c,ds_e
        cp 0Ah
        jr z,ds_e
        call drawch
        call advx
        jr ds_1
ds_e:   xor a
        ld (srcmem),a
        pop hl
        ld (chpos),hl
        pop hl
        ld (pbpos),hl
        pop af
        ld (pbch),a
        pop af
        ld (pbflag),a
        ret

; draws number A (0-255) in decimal
drawnum:
        ld hl,numbuf+3
        ld (hl),0
nb_1:   dec hl
        ld b,0
nb_2:   cp 10
        jr c,nb_3
        sub 10
        inc b
        jr nb_2
nb_3:   add a,'0'
        ld (hl),a
        ld a,b
        or a
        jr nz,nb_1
        jp drawcodes

;=====================================================================
;  FONT: ASCII copied from the MSX ROM + accents built here
;  11-line cell: 0-1 capital letter accent, 3-10 ROM glyph;
;  each glyph takes 13 bytes (11 lines + mask of the used lines)
;=====================================================================
mkfont: ld hl,(CGPNT+1)         ; font read from the ROM with RDSLT
        ld de,8*20h
        add hl,de
        ld de,fontram
        ld b,96
mf_1:   push bc
        xor a
        ld (de),a
        inc de
        ld (de),a
        inc de
        ld (de),a
        inc de
        ld b,8
mf_r:   push bc
        push de
        ld a,(CGPNT)
        call RDSLT
        pop de
        ld (de),a
        inc de
        inc hl
        pop bc
        djnz mf_r
        inc de                  ; mask (computed later)
        inc de
        pop bc
        djnz mf_1
        ei
        ld hl,xgtab
mf_2:   ld a,(hl)
        inc hl
        cp 0FFh
        jp z,mkmask
        or a
        jr z,mf_cus
        ; letter + accent
        ld c,a
        ld b,(hl)
        inc hl
        push hl
        push bc
        push de
        call gaddr              ; HL = base glyph
        pop de
        push de
        ld bc,11
        ldir
        inc de
        inc de
        pop hl                  ; HL = new glyph
        pop bc                  ; C = letter, B = accent
        push de                 ; DE = next glyph
        ld a,b
        cp 6
        jr z,mf_ced
        ld a,c
        cp 'a'
        jr c,mf_up
        inc hl                  ; lowercase: clear lines 3-4 (dot of the i)
        inc hl
        inc hl
        ld (hl),0
        inc hl
        ld (hl),0
        dec hl
        dec hl                  ; accent on lines 2-3
mf_up:  ld a,b
        dec a
        add a,a
        ld e,a
        ld d,0
        push hl
        ld hl,acctab
        add hl,de
        ld a,(hl)
        inc hl
        ld c,(hl)
        pop hl
        or (hl)
        ld (hl),a
        inc hl
        ld a,c
        or (hl)
        ld (hl),a
        jr mf_nx
mf_ced: ld de,10                ; cedilla on line 10
        add hl,de
        ld a,(hl)
        or 30h
        ld (hl),a
mf_nx:  pop de
        pop hl
        jr mf_2
mf_cus: xor a                   ; drawn glyph (8 lines)
        ld (de),a
        inc de
        ld (de),a
        inc de
        ld (de),a
        inc de
        ld bc,8
        ldir
        inc de
        inc de
        jr mf_2

; mask of the non-empty lines of each glyph (bit n = line n)
mkmask: ld hl,fontram
        ld b,NGLYPH
mm_1:   push bc
        ld de,0
        ld bc,0801h
mm_2:   ld a,(hl)
        inc hl
        or a
        jr z,mm_3
        ld a,e
        or c
        ld e,a
mm_3:   rlc c
        djnz mm_2
        ld bc,0301h
mm_4:   ld a,(hl)
        inc hl
        or a
        jr z,mm_5
        ld a,d
        or c
        ld d,a
mm_5:   rlc c
        djnz mm_4
        ld (hl),e
        inc hl
        ld (hl),d
        inc hl
        pop bc
        djnz mm_1
; rearranges the font into 13 planes (11 lines + 2 of mask)
        ld hl,fontram
        ld c,20h
        ld b,NGLYPH
mp_1:   push bc
        ld d,fplanes/256
        ld e,c
        ld b,13
mp_2:   ld a,(hl)
        inc hl
        ld (de),a
        inc d
        djnz mp_2
        pop bc
        inc c
        djnz mp_1
        ret

; table HL = menutab + A*80
entptr: call mul80
        ld de,menutab
        add hl,de
        ret
mul80:  ld l,a                  ; HL = A * 80
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld d,h
        ld e,l
        add hl,hl
        add hl,hl
        add hl,de
        ret

pgptr:  ld l,a
        ld h,0
        add hl,hl
        ld de,pagepos
        add hl,de
        ret

; compares strings HL and DE (ending in 0). Z = equal. Preserves HL
streq:  push hl
sq_1:   ld a,(de)
        cp (hl)
        jr nz,sq_x
        or a
        jr z,sq_x
        inc hl
        inc de
        jr sq_1
sq_x:   pop hl
        ret

;=====================================================================
;  DATA
;=====================================================================
s_nodos2:  db "MAGAZINE requires MSX-DOS 2.",13,10,"$"
        if V_DOS1
s_loading: db "MSX2 Digital Magazine (MSX-DOS 1) - loading...",13,10,"$"
        else
s_loading: db "MSX2+ Digital Magazine - loading...",13,10,"$"
        endif
s_cache:   db "Cache: ",0
s_kb:      db " KB",0
fn_cover:  db "COVER.SCC",0
fn_cov8:   db "COVER.SC8",0
s_nomsx2:  db "MAGAZINE requires an MSX2 or newer.",13,10,"$"
s_novram:  db "MAGAZINE requires 128 KB of VRAM.",13,10,"$"
        if V_DOS1
fn_return:  db "RETURN.BAT",0
fn_magpos: db "MAGPOS.DAT",0
s_retmag:  db 13,10,"MAG",13,10,0
        endif
fn_bookmark: db "BOOKMARK.DAT",0
fn_menu:   db "MENU.TXT",0
s_img:     db "IMG",0
s_imagem:  db "IMAGEM",0
s_tit:     db "TIT",0
s_titulo:  db "TITULO",0
s_col:     db "COL",0
s_coluna:  db "COLUNA",0
s_pag:     db "PAG",0
s_pagina:  db "PAGINA",0

s_noimg:   db "[? ",0
s_cor:     db "COR",0
s_cores:   db "CORES",0
s_paleta:  db "PALETA",0
s_codigo:  db "CODIGO",0
s_code:    db "CODE",0
s_fimcmd:  db "FIM",0
s_botao:   db "BOTAO",0
s_programa: db "PROGRAMA",0
s_com:     db "COM",0
s_bat:     db "BAT",0
s_bas:     db "BAS",0
s_basic:   db "BASIC ",0
s_mag:     db "MAG",0
s_magbat:  db "MAGBAT",0
s_magprog: db "MAGPROG",0
s_magret: db "MAGRET",0
s_magpos:  db "MAGPOS",0
s_empty:   db 0
s_pasta:   db "PASTA",0
s_dir:     db "DIR",0
s_inval:   db "?",0
s_notpa:  db "Not enough memory (TPA too small)",13,10,"$"
s_contentkw: db "TIT",0,"TITULO",0,"IMG",0,"IMAGEM",0,"COL",0,"COLUNA",0,"PAG",0,"PAGINA",0,0
s_lista:   db "LISTA",0
; @COR elements by letters 2 to 4 (in E_xxx order; BORDA last)
s_elems:   db "EXT","ITU","ABE","ODA","ENU","ELE","NDI","VIS","ODI","OTA","UMM","ORD",0
s_nomenu:  db "MENU.TXT not found on the disk.",0
s_lang:    db "LANG",0
s_link:    db "LINK",0
s_header:  db "HEADER",0
s_summary: db "SUMMARY",0
s_window:  db "WINDOW",0
s_text:    db "TEXT",0
s_numbers: db "NUMBERS",0
s_marcador: db "MARCADOR",0
s_bookmark: db "BOOKMARK",0
s_idioma:  db "IDIOMA",0


; accents (2 lines): 1 acute 2 grave 3 circumflex 4 tilde 5 diaeresis
acctab: db 10h,20h, 40h,20h, 20h,50h, 68h,0B0h, 50h,00h

; extra glyphs starting at code 80h
;   letter,accent  (6 = cedilla)   or   0, 8 bitmap lines
xgtab:
        db 'A',2, 'A',1, 'A',3, 'A',4, 'A',5, 'C',6          ; 80-85
        db 'E',2, 'E',1, 'E',3, 'E',5                        ; 86-89
        db 'I',2, 'I',1, 'I',3, 'I',5                        ; 8A-8D
        db 'N',4, 'O',2, 'O',1, 'O',3, 'O',4, 'O',5          ; 8E-93
        db 'U',2, 'U',1, 'U',3, 'U',5                        ; 94-97
        db 'a',2, 'a',1, 'a',3, 'a',4, 'a',5, 'c',6          ; 98-9D
        db 'e',2, 'e',1, 'e',3, 'e',5                        ; 9E-A1
        db 'i',2, 'i',1, 'i',3, 'i',5                        ; A2-A5
        db 'n',4, 'o',2, 'o',1, 'o',3, 'o',4, 'o',5          ; A6-AB
        db 'u',2, 'u',1, 'u',3, 'u',5                        ; AC-AF
        db 0, 60h,10h,70h,90h,70h,00h,0F0h,00h   ; B0 ª
        db 0, 60h,90h,90h,90h,60h,00h,0F0h,00h   ; B1 º
        db 0, 60h,90h,90h,60h,00h,00h,00h,00h    ; B2 °
        db 0, 00h,24h,48h,90h,48h,24h,00h,00h    ; B3 «
        db 0, 00h,90h,48h,24h,48h,90h,00h,00h    ; B4 »
        db 0, 20h,00h,20h,40h,80h,88h,70h,00h    ; B5 ¿
        db 0, 20h,00h,20h,20h,20h,20h,20h,00h    ; B6 ¡
        db 0, 48h,90h,0D8h,00h,00h,00h,00h,00h   ; B7 “
        db 0, 0D8h,48h,90h,00h,00h,00h,00h,00h   ; B8 ”
        db 0, 00h,00h,00h,0FCh,00h,00h,00h,00h   ; B9 —
        db 0, 00h,00h,00h,00h,00h,00h,0A8h,00h   ; BA …
        db 0, 00h,00h,70h,70h,70h,00h,00h,00h    ; BB •
        db 0, 38h,44h,0F0h,40h,0F0h,44h,38h,00h  ; BC €
        db 0, 78h,84h,0B4h,0A4h,0B4h,84h,78h,00h ; BD ©
        db 0, 00h,20h,40h,0FCh,40h,20h,00h,00h   ; BE ←
        db 0, 00h,10h,08h,0FCh,08h,10h,00h,00h   ; BF →
        db 0, 20h,70h,0A8h,20h,20h,20h,20h,00h   ; C0 ↑
        db 0, 20h,20h,20h,20h,0A8h,70h,20h,00h   ; C1 ↓
        db 0FFh
NGLYPH  equ 0C2h-20h

; Unicode -> internal code (1 = ignore)
unitab:
        dw 0C0h
        db 80h
        dw 0C1h
        db 81h
        dw 0C2h
        db 82h
        dw 0C3h
        db 83h
        dw 0C4h
        db 84h
        dw 0C7h
        db 85h
        dw 0C8h
        db 86h
        dw 0C9h
        db 87h
        dw 0CAh
        db 88h
        dw 0CBh
        db 89h
        dw 0CCh
        db 8Ah
        dw 0CDh
        db 8Bh
        dw 0CEh
        db 8Ch
        dw 0CFh
        db 8Dh
        dw 0D1h
        db 8Eh
        dw 0D2h
        db 8Fh
        dw 0D3h
        db 90h
        dw 0D4h
        db 91h
        dw 0D5h
        db 92h
        dw 0D6h
        db 93h
        dw 0D9h
        db 94h
        dw 0DAh
        db 95h
        dw 0DBh
        db 96h
        dw 0DCh
        db 97h
        dw 0E0h
        db 98h
        dw 0E1h
        db 99h
        dw 0E2h
        db 9Ah
        dw 0E3h
        db 9Bh
        dw 0E4h
        db 9Ch
        dw 0E7h
        db 9Dh
        dw 0E8h
        db 9Eh
        dw 0E9h
        db 9Fh
        dw 0EAh
        db 0A0h
        dw 0EBh
        db 0A1h
        dw 0ECh
        db 0A2h
        dw 0EDh
        db 0A3h
        dw 0EEh
        db 0A4h
        dw 0EFh
        db 0A5h
        dw 0F1h
        db 0A6h
        dw 0F2h
        db 0A7h
        dw 0F3h
        db 0A8h
        dw 0F4h
        db 0A9h
        dw 0F5h
        db 0AAh
        dw 0F6h
        db 0ABh
        dw 0F9h
        db 0ACh
        dw 0FAh
        db 0ADh
        dw 0FBh
        db 0AEh
        dw 0FCh
        db 0AFh
        dw 0AAh
        db 0B0h
        dw 0BAh
        db 0B1h
        dw 0B0h
        db 0B2h
        dw 0ABh
        db 0B3h
        dw 0BBh
        db 0B4h
        dw 0BFh
        db 0B5h
        dw 0A1h
        db 0B6h
        dw 201Ch
        db 0B7h
        dw 201Dh
        db 0B8h
        dw 2014h
        db 0B9h
        dw 2026h
        db 0BAh
        dw 2022h
        db 0BBh
        dw 20ACh
        db 0BCh
        dw 0A9h
        db 0BDh
        dw 2190h
        db 0BEh
        dw 2192h
        db 0BFh
        dw 2191h
        db 0C0h
        dw 2193h
        db 0C1h
        ; simple equivalents
        dw 0A0h         ; non-breaking space
        db ' '
        dw 0ADh         ; soft hyphen
        db 1
        dw 0FEFFh       ; BOM
        db 1
        dw 200Bh        ; zero-width space
        db 1
        dw 0B4h
        db 27h
        dw 2018h
        db 27h
        dw 2019h
        db 27h
        dw 201Ah
        db ','
        dw 201Eh
        db '"'
        dw 2013h
        db '-'
        dw 2010h
        db '-'
        dw 2039h
        db '<'
        dw 203Ah
        db '>'
        dw 0D7h
        db 'x'
        dw 0B7h
        db '.'
        dw 0C5h
        db 'A'
        dw 0E5h
        db 'a'
        dw 0DDh
        db 'Y'
        dw 0FDh
        db 'y'
        dw 0FFh
        db 'y'
        dw 0B2h
        db '2'
        dw 0B3h
        db '3'
        dw 0B9h
        db '1'
        dw 0
; Windows-1252 (bytes 80h-9Fh) -> Unicode
cp1252: db 80h
        dw 20ACh
        db 82h
        dw 201Ah
        db 84h
        dw 201Eh
        db 85h
        dw 2026h
        db 8Bh
        dw 2039h
        db 91h
        dw 2018h
        db 92h
        dw 2019h
        db 93h
        dw 201Ch
        db 94h
        dw 201Dh
        db 95h
        dw 2022h
        db 96h
        dw 2013h
        db 97h
        dw 2014h
        db 9Bh
        dw 203Ah
        db 0

; ----- variables with an initial value ------------------------------
; Active THEME: element colors (ink, background), border and palette.
; The menu and each article have their own (@COR, @PALETA); without these
; commands the default theme below applies (copied to themedef at startup).
theme:
colors:
        db C_BLACK,C_PAPER      ; TEXT
        db C_WHITE,C_BLUE       ; TITLE (@TIT in articles)
        db C_WHITE,C_RED        ; HEADER
        db C_WHITE,C_DGRAY      ; FOOTER
        db C_NAVY,INHERIT         ; MENU (list items)
        db C_WHITE,C_NAVY       ; SELECTION (chosen item)
        db C_DRED,INHERIT         ; INDEX (word "Contents" and rule)
        db C_RED,INHERIT          ; WARNING (file not found)
        db 10,C_BLACK           ; CODE (@CODIGO ... @FIM)
        db C_WHITE,10           ; BUTTON (@BOTAO, @LINK)
        db C_NAVY,C_WHITE       ; SUMMARY (window of @SUMMARY on the menu)
k_paper   equ colors+1
border:  db C_BLACK
; SCREEN 7 palette (0RRR0BBB, 00000GGG) - same as used in tools/
palette:
        db 00h,0        ; 0 black
        db 77h,7        ; 1 white
        db 76h,7        ; 2 paper (cream)
        db 22h,2        ; 3 dark gray
        db 44h,4        ; 4 gray
        db 66h,6        ; 5 light gray
        db 61h,1        ; 6 red
        db 30h,0        ; 7 wine
        db 16h,2        ; 8 blue
        db 13h,1        ; 9 navy blue
        db 11h,5        ; 10 green
        db 00h,2        ; 11 dark green
        db 72h,6        ; 12 yellow
        db 71h,4        ; 13 orange
        db 41h,2        ; 14 brown
        db 37h,5        ; 15 sky blue
THEMESZ  equ $-theme                ; colors + border + palette
lst_x:  dw 30                   ; list of articles (@LISTA)
lst_y:  db ITEMY
lst_w:  dw 452
sw_x:   dw 288                  ; summary window (@WINDOW x y width height)
sw_y:   db 156
sw_w:   dw 212
sw_h:   db 40
mnum:   db 1                    ; 1 = numbered contents (@NUMBERS)
ncols:  db 2                    ; starts with 2 columns
fr_x:   dw 0
fr_y:   dw 0
fr_w:   dw 0
fr_h:   dw 0
fr_clr: db 0
fr_arg: db 0
fr_cmd: db 0C0h                 ; HMMV

endprog:

; ----- interface texts in the 3 languages (UTF-8) ------------------
; They sit in the file after endprog: at startup they go to VRAM and this
; area becomes work area. After MENU.TXT (@LANG), the chosen language
; comes back into langbuf. The order of the phrases is that of ptab.
lt_en:  db "MSX2+ DIGITAL MAGAZINE",0
        db "Contents",0
        db "↑ ↓ select    ENTER read    ESC cover",0
        db "← → page    C 1/2 columns    ESC contents",0
        db "TAB/1-4 buttons   ← → page   C columns   ESC contents",0
        db "Page ",0
        db "(end)",0
        db " of ",0
        db "To open programs, start with MAG (MAG.BAT). Press a key.",0
        db "Article not found on the disk! (press a key)",0
        db "Cache: off",0
        if V_DOS1
        db "Write-protected disk: cannot open the program. Press a key.",0
        endif
lt_pt:  db "REVISTA DIGITAL MSX2+",0
        db "Índice",0
        db "↑ ↓ escolher    ENTER ler    ESC capa",0
        db "← → página    C 1/2 colunas    ESC índice",0
        db "TAB/1-4 botões   ← → página   C colunas   ESC índice",0
        db "Pág. ",0
        db "(fim)",0
        db " de ",0
        db "Para abrir programas, inicie com MAG (MAG.BAT). Tecle algo.",0
        db "Artigo não encontrado no disco! (tecle algo)",0
        db "Cache: desligado",0
        if V_DOS1
        db "Disquete protegido: não dá para abrir o programa. Tecle algo.",0
        endif
lt_es:  db "REVISTA DIGITAL MSX2+",0
        db "Índice",0
        db "↑ ↓ elegir    ENTER leer    ESC portada",0
        db "← → página    C 1/2 columnas    ESC índice",0
        db "TAB/1-4 botones   ← → página   C columnas   ESC índice",0
        db "Pág. ",0
        db "(fin)",0
        db " de ",0
        db "Para abrir programas, inicie con MAG (MAG.BAT). Pulse una tecla.",0
        db "Artículo no encontrado en el disco (pulse una tecla)",0
        db "Caché: apagada",0
        if V_DOS1
        db "Disco protegido: no se puede abrir el programa. Pulse una tecla.",0
        endif
lt_end:
        if V_DOS1
NSTR    equ 12
        else
NSTR    equ 11
        endif
        if V_DOS1
LANGSZ  equ 404                         ; largest table (checked below)
        else
LANGSZ  equ 340
        endif
VPARK   equ 0F000h                      ; VRAM 1F000h (page 1, off screen)
        if lt_pt-lt_en > LANGSZ
        .error "lt_en larger than LANGSZ"
        endif
        if lt_es-lt_pt > LANGSZ
        .error "lt_pt larger than LANGSZ"
        endif
        if lt_end-lt_es > LANGSZ
        .error "lt_es larger than LANGSZ"
        endif

;=====================================================================
;  WORK AREA (takes no space in the file). Everything stays below
;  4000h: page 1 is taken by the disk ROM during DOS calls
;  and page 2 is the cache window.
;=====================================================================
pairtab  equ (endprog+255) & 0FF00h     ; 4 bytes, 256-aligned
exptab   equ pairtab+256                ; 256 bytes, aligned
        if V_DOS1
fplanes  equ exptab+256                ; 13 x 256: font in planes
lowvars  equ fplanes+13*256
        else
fplanes  equ 4900h                     ; DOS 2: the font goes to page 1 too
                                        ; (after p1end: checked at the end)
lowvars  equ exptab+256
        endif
MASKPL   equ fplanes+11*256
hascover equ lowvars
sel      equ hascover+1
nent     equ sel+1
tmpi     equ nent+1
curart   equ tmpi+1
cnt      equ curart+1
wptr     equ cnt+1
arttitle equ wptr+2
pg       equ arttitle+2
rpg      equ pg+1
lastpg   equ rpg+1
hidpg    equ lastpg+1
endflag  equ hidpg+1
abortok  equ endflag+1
aborted  equ abortok+1
nextpos  equ aborted+1
dirpos   equ nextpos+2
wpos     equ dirpos+2
wlen     equ wpos+2
wmax     equ wlen+1
cur_x    equ wmax+1
cur_y    equ cur_x+2
colx     equ cur_y+1
colr     equ colx+2
col      equ colr+2
lstart   equ col+1
titlem   equ lstart+1
fg       equ titlem+1
bg       equ fg+1
vaddr    equ bg+1
wpage    equ vaddr+2
wp4      equ wpage+1
vpage    equ wp4+1
srcmem   equ vpage+1
mptr     equ srcmem+1
pbflag   equ mptr+2
pbch     equ pbflag+1
pbpos    equ pbch+1
chpos    equ pbpos+2
lead     equ chpos+2
cont1    equ lead+1
tbase    equ cont1+1
tidx     equ tbase+2
tlen     equ tidx+2
ibpr     equ tlen+2
ih       equ ibpr+2
ihd      equ ih+1
iwd      equ ihd+1
ixb      equ iwd+1
irpc     equ ixb+1
in_      equ irpc+1
iptr     equ in_+1
ihdr     equ iptr+2
numbuf   equ ihdr+4
cmdbuf   equ numbuf+4
fnbuf    equ cmdbuf+10
biosad   equ fnbuf+14
cachok   equ biosad+2
nseg     equ cachok+1
segtab   equ nseg+1
maptab   equ segtab+MAXSEG
p2orig   equ maptab+2
psize    equ p2orig+1
cnum     equ psize+3
cfree    equ cnum+1
csize    equ cfree+3
crem     equ csize+2
chand    equ crem+2
centry   equ chand+1
caddr    equ centry+2
xptr     equ caddr+3
xcnt     equ xptr+2
xchunk   equ xcnt+2
xdir     equ xchunk+2
orn      equ xdir+1
mayfl    equ orn+2
onm      equ mayfl+1
tobj     equ onm+2
iobj     equ tobj+O_SIZE
; this part lives in the rest of the 256-byte page of pairtab
wbuf     equ pairtab+4
lbuf     equ wbuf+90                ; accumulated text line
llen     equ lbuf+86
lx       equ llen+1
ly       equ lx+2
wmask    equ ly+1
dwn      equ wmask+2
dwr      equ dwn+1
dwp      equ dwr+1
dwva     equ dwp+2
dwpl     equ dwva+2
chbuf    equ dwpl+1
expcor   equ chbuf+1
joyant   equ expcor+1                   ; last joystick state
joyrep   equ joyant+1                   ; frame of the next repeat
joykey   equ joyrep+1                   ; 1 = the key came from the joystick
jiflast  equ joykey+1                   ; JIFFY of the last check (pre-drawing)
lnkdep   equ jiflast+1                  ; links opened (0 = article of the contents)
curent   equ lnkdep+1                   ; entry of the open article
nmtxt    equ curent+2                   ; texts without a link on the menu
sumon    equ nmtxt+1                    ; 1 = MENU.TXT has @SUMMARY
gapend   equ sumon+1
        if gapend > pairtab+256
        .error "variables went past pairtab"
        endif
        if V_DOS1
ibuf     equ iobj+O_SIZE                ; DOS 1: tbuf lives in page 3
        else
tbuf     equ iobj+O_SIZE                ; DOS 2: menutab lives in page 1
ibuf     equ tbuf+512
        endif
newpal   equ ibuf+IBUFSZ                ; 1 = apply the theme when shown
codem    equ newpal+1                   ; 1 = inside @CODIGO
ctab     equ codem+1                    ; pending spaces of a TAB
btsel    equ ctab+1                     ; chosen button (FFh = none)
btidx    equ btsel+1
nbtn     equ btidx+1                    ; buttons on each VRAM page
knownf   equ nbtn+2                     ; 1st page with a known position
resflag  equ knownf+1                   ; 1 = reopen article (resume)
resart   equ resflag+1
respg    equ resart+1
resoff   equ respg+1
rescm    equ resoff+2
mtop     equ rescm+1                    ; 1st visible item of the contents
nvis     equ mtop+1                     ; visible items
lmwin    equ nvis+1                     ; 1 = reading only the window again
eslot    equ lmwin+1
odir     equ eslot+1                    ; folder of the file to open (oopen)
artdir   equ odir+1                     ; folder of the open article
folderdir equ artdir+1                   ; current @PASTA of MENU.TXT
fdir     equ folderdir+1                 ; folder read by readfname
ndir     equ fdir+1                     ; folders in the table
msxver   equ ndir+1                     ; 1 = MSX2 (V9938), 2 = MSX2+
lang     equ msxver+1                   ; language: 0 EN, 1 PT, 2 ES
ptab     equ lang+1                     ; pointers to the phrases in langbuf
p_title  equ ptab
p_index  equ ptab+2
p_menuhelp equ ptab+4
p_arthelp equ ptab+6
p_btnhelp equ ptab+8
p_page   equ ptab+10
p_end    equ ptab+12
p_of     equ ptab+14
p_nobat  equ ptab+16
p_noart  equ ptab+18
p_nocache equ ptab+20
p_protect equ ptab+22
ramend   equ ptab+NSTR*2
        if V_DOS1 = 0
langbuf  equ 4000h                      ; phrases of the chosen language: in
                                        ; page 1 (only the magazine reads them)
menutab  equ langbuf+LANGSZ             ; contents window: page 1 too (DOS
                                        ; calls never get pointers into it)
        else
; DOS 1: the same tables at the end of page 1; the cache stops before them
menutab  equ 8000h-(MAXVIS*80+MAXLNK*80+80+62+MAXMTXT*MTXSZ)
        endif
frames   equ menutab+MAXVIS*80              ; link history (entries + page)
lnkent   equ frames+MAXLNK*80               ; entry of the open link
hdrbuf   equ lnkent+80                      ; @HEADER of the article
mtexts   equ hdrbuf+62                      ; @TEXT of the menu
p1end    equ mtexts+MAXMTXT*MTXSZ
        if V_DOS1 = 0
        if p1end > fplanes
        .error "page 1 tables run into the font"
        endif
        endif

; page 3 (C000h-): above everything DOS/BIOS switches pages for,
; below the stack (startup checks that the TPA goes beyond hiend+512)
pagepos  equ HIRAM                      ; start of each page
pagecm   equ pagepos+MAXPG*2            ; page starts inside code
bttab    equ pagecm+MAXPG               ; 2 VRAM pages x MAXBTN
envbuf   equ bttab+2*MAXBTN*BTSZ        ; environment variables
cdir     equ envbuf+80                  ; cache directory
themedef  equ cdir+MAXCE*CE_SIZE         ; default theme
thememenu  equ themedef+THEMESZ             ; menu theme
magtitle equ thememenu+THEMESZ             ; magazine name (@TIT of the menu)
nmimg    equ magtitle+82                ; menu pictures
mimp     equ nmimg+1
mimgs    equ mimp+2
dirtab   equ mimgs+MAXMIMG*MIMGSZ       ; folders (MAXDIR x DIRLEN)
pathbuf  equ dirtab+MAXDIR*DIRLEN       ; full path for DOS
bmon     equ pathbuf+64                 ; 1 = @MARCADOR: keep a bookmark
bmlast   equ bmon+1                     ; last BOOKMARK.DAT read/written
hiend0   equ bmlast+48
        if V_DOS1
fcbs     equ hiend0                     ; DOS 1: FCBs of the open files
wfcb     equ fcbs+NFCB*FCBSZ            ; FCB for writing
fcbuse   equ wfcb+FCBSZ                 ; 1 = FCB in use
dosa     equ fcbuse+NFCB
stk0     equ dosa+1                     ; initial stack (to abort)
odiskv   equ stk0+2                     ; original DISKVE and BREAKV
obreak   equ odiskv+2
wflag    equ obreak+2                   ; 1 = writing (error: ignore)
derr     equ wflag+1                    ; there was an error while writing
vflag    equ derr+1                     ; 1 = empty RETURN.BAT on exit
cxbase   equ vflag+1                    ; address of the cache "segment"
tbuf     equ cxbase+1                   ; text buffer (512)
langbuf  equ tbuf+512                   ; phrases of the chosen language
hiend    equ langbuf+LANGSZ
        else
stk0     equ hiend0                     ; initial stack (to recover)
wflag    equ stk0+2                     ; 1 = writing the bookmark
whand    equ wflag+1                    ; handle of the file being written
hiend    equ whand+1
        endif
fontram  equ 8000h              ; temporary font (startup only): page 2
                                ; does not hold anything from the cache yet

        if ramend > 4000h
        .error "work area went past 4000h"
        endif
        if NGLYPH*13 > 4000h
        .error "temporary font does not fit in page 2"
        endif

        end start
