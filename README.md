# Digital Magazine for MSX2+ (MSX-DOS 2)

*Versão em português: [README.pt-BR.md](README.pt-BR.md)*

A digital magazine written in Z80 assembly. It runs as **MAGAZINE.COM** on **MSX-DOS 2**, on an **MSX2+**, from a **720 KB floppy disk**.

There is also a **second build, for MSX2 with MSX-DOS 1, 64 KB of RAM and 128 KB of VRAM**. It comes from the same source code. See [MSX2 / MSX-DOS 1 version](#msx2--msx-dos-1--64-kb-version).

| Cover (SCREEN 12) | Contents | Article in 2 columns | Article in 1 column |
|---|---|---|---|
| ![cover](docs/1-capa.png) | ![menu](docs/2-menu.png) | ![2 columns](docs/3-artigo-2colunas.png) | ![1 column](docs/4-artigo-1coluna.png) |

## Features

* **SCREEN 12 cover**: 256×212 dots in YJK, with 19,268 colors. It is the MSX2+ mode with the most colors (V9958 VDP).
* **Contents and articles in SCREEN 7**: 512×212 dots, the highest VDP resolution. Fits 2 columns of 40 characters or 1 column of 82.
* **Navigable contents**: the ↑ ↓ arrows choose the article and ENTER opens it.
* **Interface in English, Portuguese or Spanish**: English is the default; `@LANG EN`, `@LANG PT` or `@LANG ES` in `MENU.TXT` chooses the language of the footers, of the word "Contents/Índice" and of the warnings.
* **Bookmark**: with `@BOOKMARK` in `MENU.TXT`, the magazine remembers the article and the page where the reader stopped, in a file on its own disk, and goes back there the next time it is opened.
* **Joystick**: the joystick arrows and buttons A and B (port 1 or 2) do the same as the keyboard.
* **Articles in TXT**: the text is wrapped and paginated automatically. The `@TITLE`, `@IMAGE`, `@COLUMN` and `@PAGE` commands give titles, images and column or page breaks.
* **Code blocks** (`@CODE` … `@END`) for technical articles: lines show as they are, with spaces and TABs, on a band of their own color.
* **External programs**: a contents entry or a **button** inside an article opens a `.COM`, `.BAT` or `.BAS` from the disk. When the program ends, the magazine comes back to the same place.
* **Links between articles**: a `@LINK FILE.TXT text` button opens another article; ESC goes back to the article and the page you came from. Linked articles do not need to be in the contents.
* **Header per article**: `@HEADER text` in an article replaces the contents title on the top band.
* **Optional extras on the contents**: free texts anywhere on the screen (`@TEXT`), a window with a summary of the selected article (`@SUMMARY`, `@WINDOW`) and numbering that can be turned off (`@NUMBERS OFF`).
* **Folders (subdirectories)**: articles, images and programs can be in folders on the disk, with `@FOLDER` in the contents or paths such as `ARTIGOS/HISTORIA.TXT`.
* **Images in the middle of the text**, centered in the column. If an image does not fit in the space left, it moves to the next column or page.
* **UTF-8**: accents typed on the PC show up on the MSX. The program also accepts files from old Notepad (Windows-1252/Latin-1), detected automatically.
* **Three-level cache** (see below).

## Cache: why pages are fast

1. **File cache in mapped memory.** At startup the magazine asks MSX-DOS 2 for up to 192 KB of Memory Mapper (16 KB segments). Cover, contents, articles and images are read from the disk **only once** and then come from RAM. The cache size is shown in the contents footer.
   - When a new article does not fit, the cache is emptied and the article is loaded again.
   - An image that does not fit is read straight from the disk.
   - Without free mapper memory, the magazine works the same, only reading from the disk.
2. **Video cache (pre-drawing).** SCREEN 7 has two VRAM pages. Each magazine page is drawn on the hidden VRAM page and shows up all at once, with no "drawing" effect. While you read, the **next** page is already being drawn on the hidden page, and pressing → shows it instantly. If a key is pressed in the middle of this pre-drawing, it is interrupted so the magazine responds right away.
3. **Font cache.** The font is arranged in line "planes", together with a mask of the used lines and a table that already converts each line of dots into the current colors. Each text line is built whole and sent to the VDP at once, skipping empty lines.

Measured in the simulator (Z80 CPU time at 3.58 MHz; the time of a real disk depends on the "read from disk" column):

| Action | Previous version (BLOAD, no cache) | This version |
|---|---|---|
| Next page | 963 ms + 1.5 KB read from disk | **0 ms**, nothing read from disk |
| Previous page | 1,020 ms + 9.4 KB | 670 ms, nothing read from disk |
| Toggle 1/2 columns | 712 ms + 9.4 KB | 476 ms, nothing read from disk |
| Back to the cover | 763 ms + 55 KB | 730 ms, nothing read from disk |

## How to use

| Where | Key | Action |
|---|---|---|
| Cover | any key | opens the contents |
| Cover | ESC | back to MSX-DOS |
| Contents | ↑ ↓ | chooses the article (the list scrolls page by page) |
| Contents | ENTER / SPACE / → | opens the article (or runs it, if it is a program, marked with »)|
| Contents | ESC | back to the cover |
| Article | → ↓ SPACE ENTER | next page |
| Article | ← ↑ | previous page |
| Article | C | toggles between 1 and 2 columns |
| Article | 1 to 4 | runs the button (or follows the link) with that number |
| Article | TAB, then ENTER | chooses a button and runs it |
| Article | ESC | back to the contents (or to the previous article, after a link) |

**Joystick** (port 1 or 2; the keyboard still works at the same time):

| Where | Joystick | Action |
|---|---|---|
| Everywhere | button A | same as ENTER |
| Everywhere | button B | same as ESC (back) |
| Contents | ↑ ↓ | chooses the article |
| Contents | → | opens the article |
| Article | → ← | next / previous page |
| Article | ↑ ↓ | choose a button on the page (A runs it); on a page without buttons, they change the page |

Holding a direction makes it repeat (after 0.4 s, about 10 times per second). Buttons must be released before they count again. Diagonals are ignored. The joystick also interrupts the pre-drawing of a page, like a key.

At the MSX-DOS 2 prompt, type `MAG`, which runs `MAG.BAT`. The generated disk has an `AUTOEXEC.BAT` that does this by itself. You can also type `MAGAZINE`, but then external programs do not open: the magazine warns you and asks you to use `MAG`. The program also restores the screen if it is interrupted with CTRL+STOP. On MSX-DOS 1, it just warns that it needs DOS 2 and quits.

## Interface language

The magazine interface (help footers, the word above the list, "Page", "(end)", the warnings and the default magazine name) is in **English**. A line in `MENU.TXT` chooses another language:

```
@LANG PT        ; Portuguese  (PT, PORTUGUESE)
@LANG EN        ; English     (the default, without @LANG)
@LANG ES        ; Spanish     (ES, SPANISH)
```

| Text | EN | PT | ES |
|---|---|---|---|
| above the list | Contents | Índice | Índice |
| contents footer | ↑ ↓ select · ENTER read · ESC cover | ↑ ↓ escolher · ENTER ler · ESC capa | ↑ ↓ elegir · ENTER leer · ESC portada |
| article footer | Page 3 … (end) · ← → page · C 1/2 columns · ESC contents | Pág. 3 … (fim) · ← → página · C 1/2 colunas · ESC índice | Pág. 3 … (fin) · ← → página · C 1/2 columnas · ESC índice |

![interface in English, Portuguese and Spanish](docs/11-idiomas.png)

The messages shown before `MENU.TXT` is read (for example "MAGAZINE requires an MSX2 or newer.", "MENU.TXT not found on the disk.") are always in English. The commands of `MENU.TXT` and of the articles (`@TITLE`, `@FOLDER`, `@BUTTON`, `@CODE`...) stay the same in every language.

How it works: the texts of the three languages sit at the end of `MAGAZINE.COM`, after the program area. At startup they are copied to an off-screen VRAM area (page 1, 1F000h), because the magazine work area takes that place in RAM. After `MENU.TXT` is read, only the chosen language comes back to RAM (about 340 bytes: in page 1 in the DOS 2 version, in page 3 in the DOS 1 version).

## Bookmark (reading position)

With the line below in `MENU.TXT`, the magazine keeps the article and the page of the last reading and goes back to them the next time it is opened. Both versions (DOS 2 and DOS 1) do it.

```
@BOOKMARK       ; also accepts @BOOKMARK
```

* **Where:** in the `BOOKMARK.DAT` file, next to `MENU.TXT`. Each magazine has its own bookmark, because each one is on its own disk (or folder).
* **When it is written:** when the reader leaves an article with ESC (or button B), and only if the page changed since the last time. Writing costs a moment of disk access, which is why it is not done at every page. If the computer is turned off in the middle of an article, without going back to the contents, the bookmark keeps the previous position.
* **When it is read:** when the magazine starts. The cover appears as usual; after any key, the magazine opens the article directly on the marked page, with the same number of columns. ESC goes to the contents, with that article selected. ESC on the cover quits, as always.
* **Coming back from a program** (`MAGPOS`) has priority: the magazine goes back to where the program was called, and the bookmark is not used.
* **Content:** one line of text, like `MAGPOS`, plus the name of the article: `00001 00002 01931 00000 00002 HISTORIA.TXT` (article, page, position of the page in the text, code block, columns, file). If `MENU.TXT` changes and that item is no longer the same file, the bookmark is ignored and the magazine starts on the contents as usual. To forget the position, delete `BOOKMARK.DAT`.
* **Write-protected disk (or another write error):** the magazine does not show an error and keeps working; it just stops trying to write the bookmark until it is opened again. On DOS 2 it sets a disk error routine (`64h`) that answers "abort" only while the bookmark is being written, and the abort routine goes back to the contents. On DOS 1 the disk error vector does the same (`DISKVE`).

Without `@BOOKMARK`, the magazine never writes to the disk except for the files used to run programs.

## The disk

| File | What it is |
|---|---|
| `MSXDOS2.SYS`, `COMMAND2.COM` | the system, taken from the template disk `system2/BASE.DSK` (MSX-DOS 2.44, by ASCII; do not redistribute it), together with `UTILS\`, `HELP\`, `REBOOT.BAT` etc. |
| `MAG.BAT` | opens the magazine and the programs chosen in it (created by `mkdisk.py`) |
| `AUTOEXEC.BAT` | the template disk's one with a `MAG` line added (or just `MAG`, created by `mkdisk.py`) |
| `AUTOEXEC.BAS` | `CALL SYSTEM("MAG")`, in case the computer starts in BASIC |
| `MAGAZINE.COM` | the program (about 10 KB) |
| `COVER.SCC` | the cover in SCREEN 12 (BSAVE or raw format) |
| `COVER.SC8` | the same cover in SCREEN 8, used on an MSX2 (V9938) |
| `MENU.TXT` | the contents |
| `MENU.IMG` | the contents picture |
| `ARTIGOS\`, `HISTORIA\` | folders with the articles (`*.TXT`) and their images (`*.IMG`) |
| `PROGS\` | programs opened from the contents or from buttons (in the sample: `HELLO.COM` and `DEMO.BAS`) |

`MAGAZINE.COM`, `MENU.TXT`, the cover and `MAG.BAT` live in the magazine folder (usually the root). Everything else can be wherever you want, in folders.

To make the disk boot straight into MSX-DOS 2, there are several ways:

* **Simplest:** on an MSX or emulator with MSX-DOS 2, format a 720 KB disk (`FORMAT`), copy `MSXDOS2.SYS` and `COMMAND2.COM`, and then the files from `dist2/`.
* **Build the image from the system disk (recommended):** `system2/BASE.DSK` is the MSX-DOS 2.44 disk and `system1/BASE.DSK` the MSX-DOS 1.03 one. `./build.sh` writes the magazine on top of them with `mkdisk.py --base`: the boot sector, the system, the volume name, the `UTILS` and `HELP` folders and the other files of the original disk stay there, with their original dates. The system is written first, in the same clusters as the original. The MSX-DOS 2.44 `AUTOEXEC.BAT` is kept and gets a `MAG` line before the final `reboot %1`. The DOS 1 disk has no `AUTOEXEC.BAT`, so `mkdisk.py` creates one. Use `--system-only` to take only the system, `AUTOEXEC.BAT` and `REBOOT.BAT`, without `UTILS` and `HELP`. These disks belong to ASCII: use them freely on your own copies, but do not publish them with the magazine.
* **Build the image from loose files:** put `MSXDOS2.SYS` and `COMMAND2.COM` in `system2/`. Optionally also put `BOOT.DSK` there, a 720 KB image formatted by MSX-DOS 2 itself, to copy its boot sector. Then run `./build.sh`.
* **In openMSX:** you can use a PC folder as a disk, with MSX-DOS 2 on the machine.

## MENU.TXT and articles

```
; lines starting with ; are comments
@LANG EN
@TITLE MSX Revista Digital — Edição nº 1
@IMAGE MENU.IMG 288 44
@LIST 16 38 266
@COLOR SELECTION 1 6
BEMVINDO.TXT  Bem-vindo à revista digital
HISTORIA.TXT  A história do MSX
```

Each item line is `FILE.TXT  Title shown in the contents`. The sample edition is in Portuguese; the commands are the same for any language.

`MENU.TXT` commands:

| Command | Effect |
|---|---|
| `@TITLE text` | magazine name in the contents header |
| `@IMAGE PHOTO.IMG x y` | picture on the menu, with its corner at (x, y). x goes from 0 to 511 and y from 0 to 211. Without x, the picture sits against the right edge; without y, it goes at the height of the list. Up to 4 pictures. |
| `@LIST x y width` | position and width of the article list. The default is `30 38 452`. Make the list narrower so it does not cover the pictures, because it is drawn on top of them. |
| `@COLOR ELEMENT ink background` | colors of one part of the **menu** screen (numbers from the table below; the background is optional) |
| `@PALETTE color R G B` | changes the shade of one of the 16 colors **on the menu** (R, G and B from 0 to 7) |
| `@LANG PT` | interface language: `EN` (default), `PT` or `ES`. See [Interface language](#interface-language). |
| `@BOOKMARK` | keeps the reading position (`BOOKMARK.DAT`) and goes back to it the next time. See [Bookmark](#bookmark-reading-position). |
| `@TEXT x y text` | free text on the contents screen, with no link, at (x, y). Up to 5 texts of 60 letters; colors of the `TEXT` element. |
| `@SUMMARY text` | on the line(s) **after** an item: summary of that article, shown in a window while the item is selected. Several `@SUMMARY` lines are joined. Items without `@SUMMARY` show no window. |
| `@WINDOW x y width height` | position and size of the summary window. The default is `288 156 212 40` (4 lines of about 34 letters). The window always ends above the footer: y goes up to 182 and the height is cut to fit (at least 16, one line). Colors of the `SUMMARY` element. |
| `@NUMBERS OFF` | turns off the numbers in front of the items (`@NUMBERS ON` turns them back on; `NO` and `0` also turn them off). The number keys still open the programs. |
| `@FOLDER NAME` | folder of the articles and programs on the following lines, up to the next `@FOLDER`. `@FOLDER` alone goes back to the magazine folder. See [Folders](#folders-subdirectories). |

### Colors per article and menu

Each screen has its own color scheme:

* **Menu:** uses the `@COLOR` and `@PALETTE` of `MENU.TXT`.
* **Article:** uses the `@COLOR` and `@PALETTE` written **at the start of the TXT itself**, before the first text, `@TITLE`, `@IMAGE`, `@COLUMN` or `@PAGE`. Blank lines and comments (`@ text`) may come before them.
* **Whatever is not defined** keeps the default colors from the table below. An article does **not** inherit the colors of the menu or of another article.

The palette changes at the very moment the page appears. When going back to the contents, the magazine restores the menu colors.

```
@ Colors for this article only
@COLOR TEXT      1 9
@COLOR TITLE     9 12
@COLOR HEADER  9 12
@COLOR FOOTER    12 9
@COLOR BORDER      9
@PALETTE 9 0 0 2
@TITLE A história do MSX
Em 1983, ...
```

![article with its own colors](docs/6-artigo-tema.png)

`@COLOR` elements:

| Element | What it paints | Default (ink background) |
|---|---|---|
| `TEXT` | article text and the background of every screen | 0 2 |
| `TITLE` | `@TITLE` bands inside articles | 1 8 |
| `HEADER` | top band | 1 6 |
| `FOOTER` | bottom band | 1 3 |
| `MENU` | list items | 9, TEXT background |
| `SELECTION` | chosen item | 1 9 |
| `CONTENTS` | the word "Contents" and the rule | 7, TEXT background |
| `WARNING` | file not found messages | 6, TEXT background |
| `CODE` | `@CODE` blocks | 10 0 |
| `BUTTON` | `@BUTTON` and `@LINK` buttons | 1 10 |
| `SUMMARY` | summary window of the contents (frame in the ink color) | 9 1 |
| `BORDER` | screen border (one color only) | 0 |

The default palette (16 colors). Every screen starts with it: the contents and each article; it only changes where there is a `@PALETTE`. R, G and B go from 0 to 7, in the same form as `@PALETTE`:

| no. | color | R G B | no. | color | R G B |
|---|---|---|---|---|---|
| 0 | black | 0 0 0 | 8 | blue | 1 2 6 |
| 1 | white | 7 7 7 | 9 | navy blue | 1 1 3 |
| 2 | cream (paper) | 7 7 6 | 10 | green | 1 5 1 |
| 3 | dark gray | 2 2 2 | 11 | dark green | 0 2 0 |
| 4 | gray | 4 4 4 | 12 | yellow | 7 6 2 |
| 5 | light gray | 6 6 6 | 13 | orange | 7 4 1 |
| 6 | red | 6 1 1 | 14 | brown | 4 2 1 |
| 7 | wine | 3 0 0 | 15 | sky blue | 3 5 7 |

With no `@COLOR`, each part of the screen uses the default ink and background of the elements table above. An article does not inherit the colors of the contents or of another article: it always starts from this palette and those colors, and changes only what is defined at the start of its own TXT.

Example of a dark theme for the menu (already commented out in the sample `MENU.TXT`; on the sample disk, the article "A história do MSX" has a theme of its own):

```
@COLOR TEXT    1 9
@COLOR MENU    12
@COLOR SELECTION  9 12
@COLOR CONTENTS  15
@COLOR TITLE   9 15
@COLOR BORDER    9
@PALETTE 9 0 0 2
```

![menu with a dark theme](docs/5-menu-tema.png)

> `.IMG` images use the same palette. So `@COLOR` does not affect them, but `@PALETTE` also changes the colors of the pictures that use that color. Pick a color that is rarely used in the photos, or convert the photos with that in mind.

In articles, write each paragraph on a single line and leave a blank line between paragraphs. Commands go at the start of the line:

| Command | Effect |
|---|---|
| `@TITLE text` | highlighted title |
| `@IMAGE PHOTO.IMG` | inserts the image |
| `@COLUMN` / `@PAGE` | jumps to the next column / page |
| `@CODE` … `@END` | code block |
| `@BUTTON PROG.COM text` | button that runs the program |
| `@LINK OTHER.TXT text` | button that opens another article (see [Links between articles](#links-between-articles)) |
| `@HEADER text` | text of the top band of this article, in place of the title from the contents |
| `@@text` | shows a line that starts with `@` |
| `@anything else` | comment, not shown |

Commands are written in English and may be in upper or lower case (`@TITLE`, `@title`).

### Code blocks

```
@CODE
; Prints a message through MSX-DOS
	org	0100h
start:	ld	de,text		; DE = message
	ld	c,09h		; _STROUT
	call	0005h
	ret
@END
```

* **Lines:** each line of the file is one line on the screen, without joining words. Spaces stay as they are and TAB advances to the next multiple of 4 characters.
* **Long lines:** continue on the next line, cut at the character (40 characters in 2 columns, 82 in 1 column).
* **Commands inside the block:** do not apply. `@TITLE`, `@IMAGE` etc. show as text; only a line starting with `@END` ends the block.
* **Pages:** a block can span columns and pages.
* **Colors:** the band uses the `CODE` element of `@COLOR` (default: green on black).

### External programs

**In the contents:** put a program in place of the article. It shows with `»` and ENTER runs it:

```
HELLO.COM     Programa de exemplo (HELLO.COM)
DEMO.BAS      Demonstração em BASIC
```

**In an article:** use a button. Each page takes up to 4 buttons, numbered 1 to 4 on that page. Press the number, or TAB to choose and ENTER to run. The button color is the `BUTTON` element of `@COLOR`; the chosen button uses the `SELECTION` color. Without text, the button shows the file name.

```
@BUTTON HELLO.COM Open the sample program
@BUTTON DEMO.BAS BASIC demo
```

![code block and button](docs/7-codigo-botao.png) ![button chosen with TAB](docs/8-botao-escolhido.png)

**How it works.** MSX-DOS 2 has no function for a program to load another one and then come back. So the magazine talks to `MAG.BAT` through **environment variables**:

```
SET MAGBAT=1
SET MAGPROG=
SET MAGRET=
MAGAZINE
%MAGPROG%
%MAGRET%
```

1. When a program is chosen, the magazine stores `MAGPROG` (the command), `MAGRET=MAG` and `MAGPOS` (article, page, position in the text and number of columns). Then it restores the screen and quits.
2. The batch runs `%MAGPROG%` and then `%MAGRET%`, that is, `MAG`. This runs `MAG.BAT` again, which reopens the magazine.
3. When it opens, the magazine reads and deletes `MAGPOS` and goes straight back to the same page or the same contents item, without going through the cover.
4. On a normal exit (ESC on the cover), the magazine deletes `MAGBAT` and the batch ends.

Program types:

* **`.COM` and `.BAT`:** run directly.
* **`.BAS`:** runs with `BASIC PROG.BAS`. BASIC does not go back to the batch by itself, so the program must end with `CALL SYSTEM("MAG")`, like the sample `DEMO.BAS`.
* **Parameters:** the command is just the file name, with no parameters. To pass parameters, create a `.BAT` that calls the program and point the button at it.

Going back from page N to an earlier page can take a few tenths of a second per page. When coming back from a program, the magazine only knows the position of the current page, and the earlier ones are recomputed the first time.

### Links between articles

![link buttons and the linked article with its own header](docs/13-link.png)

Any button whose file is not a program (`.COM`, `.BAT`, `.BAS`) opens that file as an article. `@LINK` is the same as `@BUTTON`, it only makes the intent clearer:

```
@LINK SIGLAS.TXT Glossary: the MSX acronyms
@LINK \HISTORIA\HISTORIA.TXT The history of MSX
```

* Choose the link like any other button: by its number, or with TAB and ENTER (↑ ↓ and A with the joystick).
* **ESC goes back** to the article and the page where the link was. Links can be chained up to **4 levels** deep; past that, the link is ignored.
* The header of the linked article is the text of the button, unless the article has its own `@HEADER`.
* Linked articles do not need to be in `MENU.TXT`. On the sample disk, `SIGLAS.TXT` is only reached through a link.
* Paths follow the same rules as buttons: relative to the folder of the current article, `\` from the magazine folder, `..` for the folder above. The DOS 1 version only uses the file name.
* The bookmark (`@BOOKMARK`) and the return from programs remember the article that was opened **from the contents** and the page where the first link was.

![contents with free texts, summary window and numbering](docs/12-menu-resumo.png)

### Contents extras: texts, summary and numbering

All optional, in `MENU.TXT`:

```
@TEXT 26 150 Use the arrows to go through the articles
@TEXT 26 162 and see a summary of each one.
@WINDOW 288 158 216 40
;@NUMBERS OFF
BEMVINDO.TXT  Welcome to the digital magazine
@SUMMARY How to navigate, images, programs and
@SUMMARY links that lead from one article to another.
HISTORIA.TXT  The history of MSX
@SUMMARY From the Japanese standard of 1983 to the MSX2+.
```

* The summary window only appears on items that have `@SUMMARY`; on the others its area is cleared. The text is wrapped to fit the window; what does not fit is cut. Do not put the window over a picture: the cleared area would erase that part of it.
* The summary is read from `MENU.TXT` (which is in the cache) each time the selection changes: it takes about 0.08 s.
* `@TEXT` is drawn after the list, so it may sit next to it or under it. Mind the pictures (`@IMAGE`) and the window: everything is drawn on top of the pictures.

### Folders (subdirectories)

Articles, images and programs can be in folders. Paths use `/` or `\` (either one):

```
@FOLDER ARTIGOS
BEMVINDO.TXT  Bem-vindo à revista digital      → ARTIGOS\BEMVINDO.TXT
EDICAO.TXT    Como criar a sua própria edição  → ARTIGOS\EDICAO.TXT
@FOLDER
HISTORIA/HISTORIA.TXT  A história do MSX       → HISTORIA\HISTORIA.TXT
@FOLDER PROGS
HELLO.COM     Programa de exemplo              → PROGS\HELLO.COM
```

Rules:

* **In `MENU.TXT`**, paths start at the magazine folder or at the folder of the last `@FOLDER`. The menu `@IMAGE` always starts at the magazine folder.
* **Inside an article**, `@IMAGE` and `@BUTTON` start **at the article's folder**. So an article and its images can move together to any folder without changing anything in the TXT.
* **A leading `\`** (`@IMAGE \LOGO.IMG`, `@BUTTON \PROGS\HELLO.COM`) starts at the magazine folder.
* **`..`** goes up one folder: in the article `ARTIGOS\TECNICO.TXT`, `@BUTTON ..\PROGS\HELLO.COM` opens `PROGS\HELLO.COM`.
* Programs are run with their path (`PROGS\HELLO.COM`, `BASIC PROGS\DEMO.BAS`), but the current folder is still the magazine's. A `.BAS` that returns with `CALL SYSTEM("MAG")` keeps working.
* Files with the same name in different folders are not mixed up, not even in the cache.
* **Limits:** up to 11 different folders per edition, counting those of the contents and those of the articles; a folder path has up to 23 characters and a path written in a TXT up to 32; 8.3 names (up to 8 characters, dot and 3 characters). A path beyond these limits shows as "not found".

To build the disk with folders, give `mkdisk.py` the relative paths, starting from where the files are on the PC. The folders are created on the disk:

```sh
cd dist2
python3 ../tools/mkdisk.py magazine2.dsk MAGAZINE.COM COVER.SCC MENU.TXT MENU.IMG \
        ARTIGOS/BEMVINDO.TXT ARTIGOS/MICRO.IMG HISTORIA/HISTORIA.TXT PROGS/HELLO.COM
```

A file given with an absolute path, or with `..`, goes to the root of the disk.

## MSX2 / MSX-DOS 1 / 64 KB version

For MSX2 with the V9938 VDP, MSX-DOS 1, 64 KB of RAM and 128 KB of VRAM (for example, Panasonic FS-A1 or Sony HB-F1). It is assembled from the same `magazine.asm`:

```sh
pasmo --equ DOS1=1 src/magazine.asm MAGAZINE.COM
```

`./build.sh` already builds both versions: `dist2/magazine2.dsk` (DOS 2) and `dist1/magazine1.dsk` (DOS 1). Text, columns, images, code blocks, buttons, colors, languages and the scrolling contents work the same. The differences:

| | DOS 2 version (MSX2+) | DOS 1 version (MSX2, 64 KB) |
|---|---|---|
| Cover | `COVER.SCC` in SCREEN 12 (19,268 colors) | `COVER.SC8` in SCREEN 8 (256 colors, dithered). On an MSX2+, it uses `COVER.SCC` if it is on the disk. |
| Files | DOS 2 *handle* functions | DOS 1 FCBs (at most 3 open) |
| Folders | yes | **no**: everything is in the root, with at most 112 files. Paths written in the TXT files (`ARTIGOS/X.TXT`, `..\PROGS\HELLO.COM`, `@FOLDER`) are still accepted: the DOS 1 version only uses the file name. So the same `MENU.TXT` and articles work for both versions. |
| File cache | up to 192 KB in the Memory Mapper | **30 KB** in RAM pages 1 and 2 (8000h–BFFFh and 4000h–78E1h), which are free in the TPA; the contents window, the link history and the menu texts sit at 78E2h–7FFFh. The contents and the open article with its images fit; the cover is read from disk. |
| Pre-drawing of the next page | same (in VRAM) | same |
| Coming back from programs | environment variables | `RETURN.BAT` and `MAGPOS.DAT` files |
| System | `MSXDOS2.SYS`, `COMMAND2.COM` | `MSXDOS.SYS`, `COMMAND.COM` (also by ASCII; taken from the template disk `system1/BASE.DSK`, or put them in `system1/`) |
| Memory | TPA above C9A0h | TPA above CDD2h (a 64 KB MSX with DOS 1 goes up to about D600h) |

**Programs on DOS 1.** DOS 1 has no environment variables, so the magazine talks to the batch through files. `MAG.BAT` is:

```
MAGAZINE
RETURN
```

1. When a program is chosen, the magazine writes `RETURN.BAT` with two lines, `HELLO` and `MAG`, and `MAGPOS.DAT` with the position. Then it quits. The program name goes without the extension, because the DOS 1 `COMMAND.COM` does not accept `HELLO.COM`; a `.BAS` becomes `BASIC DEMO.BAS`.
2. `MAG.BAT` calls `RETURN.BAT`, which runs the program and then calls `MAG` again.
3. The magazine reads and deletes `MAGPOS.DAT` and goes back to the same page.
4. On a normal exit, the magazine leaves `RETURN.BAT` empty and the batch ends. `mkdisk.py --dos1` already creates `MAG.BAT`, an empty `RETURN.BAT` and `AUTOEXEC.BAT`.

Cautions:

* **The disk must not be write-protected** to open programs: the magazine writes two small files. On a protected disk the magazine works, but warns in the footer that it cannot open the program.
* **`.BAS` programs:** Disk BASIC 1 only has `CALL SYSTEM`, without the command in parentheses, and it does not continue the batch. The program must end with `CALL SYSTEM`; back at the prompt, type `MAG`. The magazine reopens on the same page, because `MAGPOS.DAT` is still there. `build.sh` generates the DOS 1 `DEMO.BAS` with this change.
* **Disk errors** (disk removed, bad sector) are handled through the DOS 1 `DISKVE` and `BREAKV` routines. The magazine restores the text screen and goes back to the prompt, instead of showing the "Abort, Retry" question hidden on the graphics screen.

**Hardware check.** At startup, both versions check the MSX version (byte 002Dh of the ROM) and the VRAM (the MODE variable). On an MSX1 or with less than 128 KB of VRAM, they warn and quit. The DOS 2 version also uses `COVER.SC8` when it runs on an MSX2 with MSX-DOS 2; that is why `build.sh` puts both covers on the disk.

![cover in SCREEN 8](docs/10-capa-screen8.png)

Converting the cover to SCREEN 8:

```sh
python3 tools/png2sc8.py photo.jpg COVER.SC8 --preview preview.png   # --no-dither to turn dithering off
```

DOS 1 version disk (everything in the root):

```sh
python3 tools/mkdisk.py --dos1 magazine1.dsk MSXDOS.SYS COMMAND.COM MAGAZINE.COM COVER.SC8 \
        MENU.TXT MENU.IMG *.TXT *.IMG HELLO.COM DEMO.BAS
```

## Building an edition (on the PC)

Requirements: `pasmo` and Python 3 with `pillow` and `numpy`.

```sh
./build.sh      # assembles MAGAZINE.COM, converts the art and builds dist2/magazine2.dsk and dist1/magazine1.dsk
```

```sh
pasmo src/magazine.asm MAGAZINE.COM
python3 tools/png2sc12.py photo.jpg COVER.SCC --preview preview.png   # SCREEN 12 cover (--mode crop|fit|stretch)
python3 tools/png2img.py drawing.png DRAWING.IMG --width 240        # image (240 = 1 column)
python3 tools/png2img.py art.png MENU.IMG --width 220               # menu picture
python3 tools/mkdisk.py [--boot-from BOOT.DSK] magazine2.dsk MSXDOS2.SYS COMMAND2.COM \
        MAGAZINE.COM COVER.SCC MENU.TXT *.TXT *.IMG ARTIGOS/*.TXT PROGS/HELLO.COM   # creates MAG.BAT and AUTOEXEC
# or on top of the system disk (boot, system, UTILS, HELP; AUTOEXEC.BAT gets MAG):
python3 tools/mkdisk.py --base system2/BASE.DSK magazine2.dsk MAGAZINE.COM COVER.SCC MENU.TXT ...
python3 tools/mkdisk.py --dos1 --base system1/BASE.DSK magazine1.dsk MAGAZINE.COM COVER.SC8 ...
```

Project layout:

| Path | Contents |
|---|---|
| `src/magazine.asm` | the program (both builds) |
| `tools/` | `mkdisk.py`, `png2sc12.py`, `png2sc8.py`, `png2img.py`, `msxpal.py`, `site2rev.py`, `simulator.py` |
| `example/` | the sample edition (`MENU.TXT`, `ARTIGOS/`, `HISTORIA/`, `PROGS/`) and its art sources in `example/art/` (`make_art.py`, `hello.asm`) |
| `system2/`, `system1/` | template system disks (not to be redistributed) |
| `dist2/`, `dist1/` | build output |

### Upgrading an old edition

Editions written with the old Portuguese commands (`@TIT`, `@IMG`, `@COR TEXTO`, `@BOTÃO`, `@CÓDIGO` … `@FIM`, `@PASTA`, `@MARCADOR`...) are converted to the English commands with:

```
python3 tools/upgrade_commands.py MENU.TXT ARTIGOS/*.TXT
```

The file keeps its encoding. `--check` only shows how many lines would change. Lines inside code blocks are not touched.

### Converting a web page

`tools/site2rev.py` turns a page (URL or saved `.html` file) into a magazine article. It writes the TXT and the already converted images, and prints the contents line:

```sh
python3 tools/site2rev.py https://example.com/article.html -o dist2/ARTIGOS \
        --menu dist2/MENU.TXT --folder ARTIGOS
```

```
https://example.com/article.html
  OMSXN001.IMG: 240x75  <- https://example.com/img/micro.png
  OMSXNASC.TXT: 3 KB, 1 images

Lines for MENU.TXT:
  ARTIGOS/OMSXNASC.TXT  O MSX “nasceu” em 1983
```

| On the page | In the article |
|---|---|
| `<h1>`–`<h6>` | `@TITLE` |
| paragraphs, `<div>`, `<br>` | paragraphs (blank line between them) |
| `<ul>`, `<ol>` | `• item` or `1. item`; sublists with `-` |
| `<pre>` | `@CODE` … `@END`, line by line, with the tabs |
| `<img>`, `<picture>` | `@IMAGE NAMExxx.IMG`. Reads `src`, `srcset` and the lazy-loading attributes (`data-src`...). Skips icons, 1-pixel images and those Pillow cannot open (such as SVG). Puts transparent images on a white background and does not enlarge small ones. |
| `<table>` | one line per row: `a \| b \| c` |
| `<blockquote>`, `<figcaption>` | paragraph (a quote goes between quotation marks) |

* **Content:** if the page has `<article>` or `<main>`, only that is used. Menus, headers, footers, sidebars, share buttons, scripts, forms and anything hidden are left out.
* **Characters:** those the magazine font lacks are replaced by similar ones. For example, `‘’` becomes `'`, `–` becomes `-`, `½` becomes `1/2`, `™` becomes `(TM)`, and letters with rare accents lose the accent.
* **Limits:** lines starting with `@` are protected (`@@`) and huge words, such as URLs, are broken to fit the column. The article is cut at 60 KB, and each code block at 200 lines.
* **Names:** files follow the 8.3 standard. The name comes from the title (`--name` picks another one) and images get a number: `OMSXN001.IMG`... If there is already a TXT with the same name in the output folder, it gets a number.
* **Options:**
  * `--max-images` (default 10): disk space runs out quickly.
  * `--width 492`: full-page images.
  * `--no-images`, `--title`, `--min-image`.
  * `--no-source`: removes the "Source: URL" line at the end.
  * For the DOS 1 version, do not use `--folder`: everything goes to the root.
* **Requirements:** only the Python standard library and Pillow. Convert only your own pages or pages you have permission to use.

The `.IMG` format is: width (2 bytes) + height (2 bytes) + lines of `width/2` bytes, with 2 pixels per byte. The colors come from the fixed 16-color palette (`tools/msxpal.py`, the same as in `magazine.asm`).

## Technical details

* **.COM loaded at 0100h.** Code and work areas stay below 4000h (0100h–33D6h in the DOS 2 version, 0100h–3FD8h in the DOS 1 version). Some tables live in page 3, between C000h and C7A0h: page positions, buttons, environment variables, cache directory, themes, magazine name, menu pictures, the folder table and the last bookmark. The assembler refuses the program if the low area goes past 4000h. At startup, if the TPA (the stack) does not go beyond C9A0h, the magazine prints "Not enough memory" and quits. In the DOS 2 version, the texts of the chosen language sit at 4000h–4153h the contents window (13 items) at 4154h–4563h, followed by the link history (4 levels), the article header and the menu texts up to 4871h, and the font at 4900h: only the magazine itself reads them, never during a DOS call (paths go to DOS through a buffer in page 3), so page 1 is fine.
* **Memory map:** page 1 (4000h–7FFFh) is taken by the disk ROM and the DOS 2 kernel during interrupts (H.TIMI), BDOS and EXTBIO. Page 2 (8000h–BFFFh) is the cache window. That is why the **stack stays where MSX-DOS puts it, at the top of the TPA (page 3)**. If the TPA ends below C000h, the cache is turned off.
* **BIOS:** called through `CALSLT` (EXPTBL, and EXBRSA for the SUB-ROM). The ROM font is read with `RDSLT`. The joystick is read with `GTSTCK`/`GTTRIG`.
* **Files:** use the MSX-DOS 2 *handle* functions (`43h` open, `48h` read, `4Ah` seek, `45h` close). External programs use environment variables (`6Bh` get, `6Ch` set). The bookmark is written with `44h` create and `49h` write. The program sets an abort routine (`63h`) to restore the screen, and a disk error routine (`64h`) for the bookmark.
* **Memory Mapper:** uses the support routines obtained through `EXTBIO` (D=4, E=2): `ALL_SEG`, `PUT_P2` and `GET_P2`. The allocated segments are freed by DOS on exit.
* **VRAM pages:** chosen through R#2, and drawing goes to the hidden page (bit A16 in R#14; DY+256 in HMMV). The pre-drawing checks the keyboard queue (PUTPNT/GETPNT) at every word, and the joystick once per frame.
* **Contents with no practical limit:** accepts up to 255 articles or programs, far more than a 720 KB disk usually holds. Memory keeps only the visible items (up to 13). When ↑ ↓ crosses the edge, the list jumps a whole page and re-reads the titles from `MENU.TXT`, which is in the cache. This takes about 0.6 s; moving inside the page is immediate. When the list does not fit, the contents shows "14-26 of 41" next to the word Contents.

  ![contents with 41 items](docs/9-indice-longo.png)
* **Folders:** each file keeps a folder number (0 = magazine folder). The folder table has 12 slots of 24 bytes in page 3. The full path, such as `HISTORIA\CORES.IMG`, is built when the file is opened. The cache compares the name and the folder number.
* **Limits:** articles of at most 64 KB; 24 files in the cache; 11 folders; images of up to 184 lines per column; 4 buttons per page; 4 levels of links; 5 texts on the contents.

## Tests

`tools/simulator.py` fills RAM with random garbage, like a real machine, and stops with an error if the stack is outside page 3 on any DOS/BIOS call or with interrupts enabled. It emulates the Z80 and the essentials of the VDP (2 SCREEN 7 pages, YJK, HMMV, palette), of the BIOS (CALSLT/RDSLT), of MSX-DOS 2 and of the Memory Mapper. It reads the files from inside the `.DSK`, saves a PNG at every key and shows the CPU time and the bytes read from disk. Use `--mapper 0` to test without a cache. A key ending in `!` is pressed during the pre-drawing, to test the interruption. The simulator also plays the role of `MAG.BAT`: it shows the program that would be run and reopens the magazine with the same environment variables. With `--no-bat`, it runs the magazine alone. The joystick is simulated with `JUP`, `JDOWN`, `JLEFT`, `JRIGHT` (directions) and `JA`, `JB` (buttons) in the key list.

```sh
python3 tools/simulator.py dist2/magazine2.dsk cbios_main_msx2_br.rom screens/ "ENTER,DOWN,ENTER,RIGHT,c,ESC"
```

Tested scenarios: 256 KB mapper, 128 KB mapper (32 KB cache, cover read from disk) and no mapper; links between articles (3 levels, ESC going back to the right page at each level, the header from the button and from `@HEADER`); the summary window changing with ↑ ↓; `@TEXT`; `@NUMBERS OFF`; the window hidden on items without `@SUMMARY` and kept above the footer; interruption of the pre-drawing; 1 and 2 columns; UTF-8 and Windows-1252 files; code blocks spanning pages; programs from the contents, by number and by TAB+ENTER; coming back to a page that starts inside a code block; magazine opened without `MAG.BAT`; articles, images and programs in folders (with `@FOLDER`, direct paths, `\` and `..`), the same name in different folders and a folder that does not exist; navigation with the joystick only (contents, articles, buttons A and B, choosing a button with ↑ ↓); disks written on top of the MSX-DOS 2.44 and 1.03 disks; the interface in English, Portuguese and Spanish (`@LANG`), in both versions; the bookmark (`@BOOKMARK`) in both versions: written when leaving an article, not written again when the page did not change, the next session going back to the same page (also page 7 of a 61 KB article read from disk, with ← recomputing the earlier pages), a bookmark for a file that is no longer in `MENU.TXT` (ignored) and a write-protected disk (the magazine keeps working and stops trying). The simulator reports every requested file that is not on the disk.

For the DOS 1 version, use `--dos1`. The simulator then offers only the MSX-DOS 1 functions (FCB) and stops with an error if the program calls a DOS 2 function. It also plays the role of the DOS 1 `MAG.BAT`, with `RETURN.BAT` and `MAGPOS.DAT` written to the simulated disk. The VDP follows the ROM: with the C-BIOS MSX2 ROM it is a V9938, without YJK; with the MSX2+ one, a V9958. `--vram 64` simulates a computer with 64 KB of VRAM.

The simulated disk keeps what the magazine writes from one run of `MAG.BAT` to the next (the `.DSK` file is never changed). `--save-to DIR` saves the written files (for example `BOOKMARK.DAT`) in a PC folder at the end, and `--add FILE` puts a PC file on the disk before starting; together they test the bookmark across two sessions. `--write-protect` simulates a write-protected disk: on DOS 2 the simulator calls the magazine's disk error routine and then its abort routine, as MSX-DOS 2 does.

```sh
python3 tools/simulator.py dist1/magazine1.dsk cbios_main_msx2_br.rom screens/ "ENTER,DOWN,ENTER,ESC" --dos1
```

Tested scenarios for the DOS 1 version: MSX2 (V9938) with the cover in SCREEN 8; MSX2+ with the cover in SCREEN 12; the same key sequence as the DOS 2 version, with programs from the contents and from buttons (including `..\PROGS\HELLO.COM`, which becomes `HELLO.COM`); links between articles (3 levels and back); pages read from the 30 KB cache identical to those read from disk; coming back through `RETURN.BAT` and `MAGPOS.DAT`; the MSX1 and 64 KB VRAM warnings. The DOS 2 version was tested on DOS 1 (it warns that it needs MSX-DOS 2) and on an MSX2 with DOS 2 (cover in SCREEN 8).

> The simulator does not reproduce the real VDP timing or the real MSX-DOS. In particular, disk errors are simulated only in a simplified way (`--write-protect`), and on DOS 1 it does not confirm whether `COMMAND.COM` accepts `BASIC PROGRAM.BAS`. `COMMAND.COM`, the batch and BASIC are simulated in a simplified way. Before distributing, test in openMSX (for example, Panasonic FS-A1WSX with MSX-DOS 2, or Panasonic FS-A1 or Sony HB-F1 with MSX-DOS 1) or on a real machine.

## License

The source code, the tools and the sample edition are under the [MIT License](LICENSE). The MSX-DOS system files (`MSXDOS2.SYS`, `COMMAND2.COM`, `MSXDOS.SYS`, `COMMAND.COM`) and the template disks in `system2/` and `system1/` belong to ASCII and are **not** included in this repository nor covered by this license.
