#!/bin/sh
# Assembles the program, converts the sample art and builds the 720 KB disks:
#   dist2/magazine2.dsk   MSX2+ / MSX-DOS 2 version
#   dist1/magazine1.dsk  MSX2 / MSX-DOS 1 / 64 KB version
# Requirements: pasmo, python3 with Pillow and numpy.
# Template disks: system2/BASE.DSK (an MSX-DOS 2 disk) and system1/BASE.DSK
# (an MSX-DOS 1 disk). If they exist, the magazine is written on top of them
# (boot sector, system, utilities and AUTOEXEC.BAT with MAG).
# Without a template: system2/MSXDOS2.SYS, system2/COMMAND2.COM and
# system2/BOOT.DSK (boot sector only), and the same in system1/ for DOS 1.
set -e
cd "$(dirname "$0")"
mkdir -p dist2
pasmo src/magazine.asm dist2/MAGAZINE.COM
pasmo example/art/hello.asm dist2/HELLO.COM
EX=example
python3 tools/png2sc12.py $EX/art/cover.png dist2/COVER.SCC --preview dist2/preview_cover.png
python3 tools/png2sc8.py  $EX/art/cover.png dist2/COVER.SC8 --preview dist2/preview_cover8.png
# The articles are in folders: the structure of dist2/ becomes the disk's
rm -rf dist2/ARTIGOS dist2/HISTORIA dist2/PROGS
mkdir -p dist2/ARTIGOS dist2/HISTORIA dist2/PROGS
python3 tools/png2img.py  $EX/art/micro.png  dist2/ARTIGOS/MICRO.IMG --width 200
python3 tools/png2img.py  $EX/art/colors.png dist2/HISTORIA/CORES.IMG --width 240
python3 tools/png2img.py  $EX/art/menu.png   dist2/MENU.IMG  --width 220
cp $EX/MENU.TXT dist2/
cp $EX/ARTIGOS/*.TXT dist2/ARTIGOS/
cp $EX/HISTORIA/*.TXT dist2/HISTORIA/
cp $EX/PROGS/DEMO.BAS dist2/PROGS/
mv dist2/HELLO.COM dist2/PROGS/
# MSX-DOS 2 files (not included in the project): put them in system2/
SYS=""
for f in system2/MSXDOS2.SYS system2/COMMAND2.COM; do [ -f "$f" ] && SYS="$SYS ../$f"; done
BOOT=""
[ -f system2/BOOT.DSK ] && BOOT="--boot-from ../system2/BOOT.DSK"
[ -f system2/BASE.DSK ] && BOOT="--base ../system2/BASE.DSK"
cd dist2
# Relative paths (FOLDER/FILE) create the folders on the disk
python3 ../tools/mkdisk.py $BOOT magazine2.dsk $SYS MAGAZINE.COM COVER.SCC COVER.SC8 \
        MENU.TXT MENU.IMG \
        ARTIGOS/BEMVINDO.TXT ARTIGOS/EDICAO.TXT ARTIGOS/ACENTOS.TXT \
        ARTIGOS/TECNICO.TXT ARTIGOS/SIGLAS.TXT ARTIGOS/MICRO.IMG \
        HISTORIA/HISTORIA.TXT HISTORIA/CORES.IMG \
        PROGS/HELLO.COM PROGS/DEMO.BAS
cd ..

# ----- MSX2 / MSX-DOS 1 / 64 KB RAM / 128 KB VRAM version -----
# Removes only the generated files: other disks kept in dist1/ survive
find dist1 -maxdepth 1 -type f ! -name "*.dsk" -delete 2>/dev/null || true
mkdir -p dist1
pasmo --equ DOS1=1 src/magazine.asm dist1/MAGAZINE.COM
cp dist2/COVER.SCC dist2/COVER.SC8 dist2/MENU.TXT dist2/MENU.IMG dist2/ARTIGOS/* \
   dist2/HISTORIA/* dist2/PROGS/HELLO.COM dist1/
# Disk BASIC 1 only has CALL SYSTEM, without the command in parentheses
sed 's/CALL SYSTEM("MAG")/CALL SYSTEM/' $EX/PROGS/DEMO.BAS > dist1/DEMO.BAS
SYS1=""
for f in system1/MSXDOS.SYS system1/COMMAND.COM; do [ -f "$f" ] && SYS1="$SYS1 ../$f"; done
BOOT1=""
[ -f system1/BOOT.DSK ] && BOOT1="--boot-from ../system1/BOOT.DSK"
[ -f system1/BASE.DSK ] && BOOT1="--base ../system1/BASE.DSK"
cd dist1
python3 ../tools/mkdisk.py --dos1 $BOOT1 magazine1.dsk $SYS1 MAGAZINE.COM COVER.SC8 COVER.SCC \
        MENU.TXT MENU.IMG BEMVINDO.TXT EDICAO.TXT ACENTOS.TXT TECNICO.TXT SIGLAS.TXT MICRO.IMG \
        HISTORIA.TXT CORES.IMG HELLO.COM DEMO.BAS
