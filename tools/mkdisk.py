#!/usr/bin/env python3
"""
mkdisk.py - builds a 720 KB MSX disk image (FAT12, .DSK) with the given
files.

Usage:
    python3 mkdisk.py [--base DOS_DISK.DSK] [--system-only] [--dos1]
                      [--boot-from DISK.DSK] MAGAZINE.DSK \\
                      [MSXDOS2.SYS COMMAND2.COM] MAGAZINE.COM COVER.SCC MENU.TXT ...

--base DISK.DSK   uses an MSX-DOS disk (for example the MSX-DOS 1.03 or the
                  2.44 one) as a template: its boot sector and ALL its files
                  and folders go into the new disk, with the original dates,
                  attributes and volume name, and the magazine files are
                  added. The system files (*.SYS, COMMAND*.COM) are written
                  first, in the original order. A magazine file with the same
                  name as a template file replaces it; the template's
                  AUTOEXEC.BAT is kept and gets a MAG line (before a final
                  "reboot", if there is one).
--system-only     with --base: from the template, only the system, the volume
                  name, AUTOEXEC.BAT and REBOOT.BAT (no UTILS, HELP...).
--dos1            disk for the MSX-DOS 1 version (MAGAZINE.COM assembled
                  with --equ DOS1=1). DOS 1 has no folders: the magazine
                  files go to the root (two with the same name are refused).
                  MAG.BAT (MAGAZINE / RETURN), an empty RETURN.BAT and
                  AUTOEXEC.BAT are created.
--boot-from DSK   only copies the boot sector of another 720 KB disk.

If MAGAZINE.COM is in the list, creates (unless already there):
  MAG.BAT       opens the magazine and the programs chosen in it, going
                back to the magazine when the program ends;
  AUTOEXEC.BAT  calls MAG as soon as MSX-DOS loads;
  AUTOEXEC.BAS  CALL SYSTEM("MAG"), in case the computer starts in BASIC (DOS 2).

MSX-DOS (MSXDOS2.SYS, COMMAND2.COM; on DOS 1, MSXDOS.SYS and COMMAND.COM)
belongs to ASCII and does not come with this project: use your system disk
with --base, or pass the files in the list.

Subdirectories (DOS 2): a file given with a relative path with folders
(e.g. ARTIGOS/HISTORIA.TXT) goes to the same folder inside the disk; the
folders are created. Absolute paths or paths with .. go to the root.

The image works in emulators (openMSX, blueMSX, WebMSX) and can be
written to a real 720 KB (2DD) disk or used on a Gotek/SD.
"""
import os
import struct
import sys
import time

SECTOR = 512
TOTAL = 1440            # 720 KB
SPC = 2                 # sectors per cluster
FAT_SET = 3
NFAT = 2
ROOT_ENT = 112
ROOT_SET = ROOT_ENT * 32 // SECTOR
DATA_SEC = 1 + NFAT * FAT_SET + ROOT_SET     # first data sector (14)
CLUSTERS = (TOTAL - DATA_SEC) // SPC

# The magazine stores the chosen program in MAGPROG and MAGRET=MAG and quits;
# the batch runs the program and calls itself (reopening the magazine).
MAG_BAT = (b"SET MAGBAT=1\r\nSET MAGPROG=\r\nSET MAGRET=\r\nMAGAZINE\r\n"
           b"%MAGPROG%\r\n%MAGRET%\r\n\x1a")
AUTOEXEC_BAT = b"MAG\r\n\x1a"
AUTOEXEC_BAS = b'10 CALL SYSTEM("MAG")\r\n\x1a'
# DOS 1: no environment variables. The magazine writes RETURN.BAT with the
# program and "MAG" (and MAGPOS.DAT with the position); with no program it
# leaves RETURN.BAT empty and the batch ends.
MAG_BAT1 = b"MAGAZINE\r\nRETURN\r\n\x1a"
SYSTEM_FILES = (b"MSXDOS2 SYS", b"MSXDOS  SYS", b"COMMAND2COM", b"COMMAND COM")


def name83(fpath):
    base = os.path.basename(fpath).upper()
    n, _, e = base.partition(".")
    if len(n) > 8 or len(e) > 3 or not n:
        sys.exit(f"Name is not 8.3: {base}")
    return n.ljust(8).encode("ascii") + e.ljust(3).encode("ascii")


def readable(name):
    n, e = name[:8].decode("latin-1").strip(), name[8:].decode("latin-1").strip()
    return n + ("." + e if e else "")


def folders(fpath):
    """Disk folders where the file goes (empty = root)."""
    if os.path.isabs(fpath):
        return []
    parts = os.path.normpath(os.path.dirname(fpath)).replace("\\", "/").split("/")
    parts = [p for p in parts if p not in ("", ".")]
    if ".." in parts:
        return []
    return [name83(p) for p in parts]


class Entry:
    """Directory entry: file, folder or volume name."""
    def __init__(self, name, attr=0x20, fdata=b"", folder=None, meta=None, orig_cl=0):
        self.name, self.attr, self.fdata, self.folder = name, attr, fdata, folder
        self.meta = meta            # bytes 12-25 of the original entry (dates...)
        self.orig_cl = orig_cl      # cluster on the template disk (order of the system files)
        self.start = None


class Folder:
    def __init__(self):
        self.ents = []

    def find(self, name):
        return next((e for e in self.ents if e.name == name and not e.attr & 0x08), None)

    def subfolder(self, name):
        e = self.find(name)
        if e is None:
            e = Entry(name, 0x10, folder=Folder())
            self.ents.append(e)
        elif e.folder is None:
            sys.exit(f"{readable(name)} is a file, not a folder")
        return e.folder

    def put(self, ent):
        """Appends; a file with the same name is replaced in place."""
        old = self.find(ent.name)
        if old is not None and old.folder is None:
            self.ents[self.ents.index(old)] = ent
            return old
        if old is not None:
            sys.exit(f"{readable(ent.name)} is already a folder")
        self.ents.append(ent)
        return None

    def n_entries(self):
        return len(self.ents)


def read_template(fpath):
    """Reads a 720 KB .DSK: boot sector and file tree."""
    d = open(fpath, "rb").read()
    if len(d) != TOTAL * SECTOR:
        sys.exit(f"{fpath}: not a 720 KB image")
    geo = struct.unpack_from("<HBHBHHBH", d, 11)
    if geo != (SECTOR, SPC, 1, NFAT, ROOT_ENT, TOTAL, 0xF9, FAT_SET):
        sys.exit(f"{fpath}: unexpected format (must be 720 KB, 2 sides, 9 sectors)")
    fat = d[SECTOR:(1 + FAT_SET) * SECTOR]

    def chain(cl):
        buf, seen = bytearray(), set()
        while 2 <= cl < 0xFF0 and cl not in seen:
            seen.add(cl)
            p = (DATA_SEC + (cl - 2) * SPC) * SECTOR
            buf += d[p:p + SPC * SECTOR]
            o = cl * 3 // 2
            v = fat[o] | (fat[o + 1] << 8)
            cl = (v >> 4) if cl & 1 else (v & 0xFFF)
        return bytes(buf)

    def directory(block):
        folder = Folder()
        for i in range(0, len(block) - 31, 32):
            e = block[i:i + 32]
            if e[0] == 0:
                break
            if e[0] == 0xE5 or e[0] == ord(".") or e[11] == 0x0F:
                continue
            name, attr = bytes(e[0:11]), e[11]
            cl, length = struct.unpack_from("<HI", e, 26)
            meta = bytes(e[12:26])
            if attr & 0x08:
                folder.ents.append(Entry(name, attr, meta=meta))
            elif attr & 0x10:
                folder.ents.append(Entry(name, attr, folder=directory(chain(cl)),
                                      meta=meta, orig_cl=cl))
            else:
                fdata = chain(cl)
                if len(fdata) < length:
                    sys.exit(f"{fpath}: {readable(name)} is corrupted")
                folder.ents.append(Entry(name, attr, fdata[:length], meta=meta, orig_cl=cl))
        return folder

    root = DATA_SEC - ROOT_SET
    return d[:SECTOR], directory(d[root * SECTOR:DATA_SEC * SECTOR])


def boot_sector(template=None):
    b = bytearray(SECTOR)
    if template:
        b[:] = open(template, "rb").read(SECTOR)
        if b[0x15] != 0xF9 or struct.unpack_from("<H", b, 0x13)[0] != TOTAL:
            sys.exit(f"{template}: the boot sector is not from a 720 KB disk")
        return b
    b[0:3] = b"\xEB\xFE\x90"
    b[3:11] = b"MAGAZINE"
    struct.pack_into("<HBHBHHBHHHH", b, 11, SECTOR, SPC, 1, NFAT, ROOT_ENT,
                     TOTAL, 0xF9, FAT_SET, 9, 2, 0)
    b[0x1E] = 0xC9          # RET: without MSX-DOS -> goes to Disk BASIC
    return b


def autoexec_with_mag(old):
    """Puts MAG into the template's AUTOEXEC.BAT (before a final "reboot")."""
    txt = old.split(b"\x1a")[0].replace(b"\r\n", b"\n").rstrip(b"\n")
    lines = txt.split(b"\n") if txt else []
    if any(x.strip().upper() == b"MAG" for x in lines):
        return old
    if lines and lines[-1].strip().upper().startswith(b"REBOOT"):
        lines.insert(len(lines) - 1, b"MAG")
    else:
        lines.append(b"MAG")
    return b"\r\n".join(lines) + b"\r\n\x1a"


def main():
    args = sys.argv[1:]

    def option(name, value=True):
        if name not in args:
            return None if value else False
        k = args.index(name)
        if not value:
            del args[k]
            return True
        v = args[k + 1]
        del args[k:k + 2]
        return v

    boot_template = option("--boot-from")
    base = option("--base")
    system_only = option("--system-only", False)
    dos1 = option("--dos1", False)
    if len(args) < 2:
        sys.exit(__doc__)
    output, files = args[0], args[1:]

    boot = None
    root_node = Folder()
    if base:
        boot, root_node = read_template(base)
        if system_only:
            keep = SYSTEM_FILES + (b"AUTOEXECBAT", b"REBOOT  BAT")
            root_node.ents = [e for e in root_node.ents if e.attr & 0x08 or e.name in keep]
        has_dos2 = root_node.find(b"MSXDOS2 SYS") is not None
        if dos1 and has_dos2:
            print(f"WARNING: {base} is an MSX-DOS 2 disk, but --dos1 was given")
        if not dos1 and not has_dos2:
            print(f"WARNING: {base} has no MSXDOS2.SYS (is it an MSX-DOS 1 disk?)")
    ours = set()
    for a in files:
        node = root_node
        for p in ([] if dos1 else folders(a)):
            node = node.subfolder(p)
        name = name83(a)
        if (id(node), name) in ours:
            sys.exit(f"two files named {readable(name)} in the same folder"
                     + (" (on DOS 1 everything goes to the root)" if dos1 else ""))
        ours.add((id(node), name))
        if node.put(Entry(name, 0x20, open(a, "rb").read())) is not None:
            print(f"  {readable(name)} from the template replaced")

    names = [e.name for e in root_node.ents if not e.attr & 0x08]
    if b"MAGAZINECOM" in names:
        sysf = (b"MSXDOS  SYS", b"COMMAND COM") if dos1 else (b"MSXDOS2 SYS", b"COMMAND2COM")
        for s in sysf:
            if s not in names:
                print(f"WARNING: missing {readable(s)} - the disk will not boot "
                      f"MSX-DOS {1 if dos1 else 2} by itself")
        extra_files = [(b"MAG     BAT", MAG_BAT1 if dos1 else MAG_BAT)]
        extra_files.append((b"RETURN  BAT", b"") if dos1 else (b"AUTOEXECBAS", AUTOEXEC_BAS))
        for name, fdata in extra_files:
            if name not in names:
                root_node.ents.append(Entry(name, 0x20, fdata))
        auto = root_node.find(b"AUTOEXECBAT")
        if auto is None:
            root_node.ents.append(Entry(b"AUTOEXECBAT", 0x20, AUTOEXEC_BAT))
        elif (id(root_node), b"AUTOEXECBAT") not in ours:
            auto.fdata = autoexec_with_mag(auto.fdata)
            print("  template AUTOEXEC.BAT kept, with MAG added")
    if root_node.n_entries() > ROOT_ENT:
        sys.exit("Too many files for the root directory")

    img = bytearray(TOTAL * SECTOR)
    img[0:SECTOR] = boot if boot else boot_sector(boot_template)
    fat = [0] * (CLUSTERS + 3)
    fat[0], fat[1] = 0xFF9, 0xFFF
    root = bytearray(ROOT_SET * SECTOR)
    t = time.localtime()
    ftime = (t.tm_hour << 11) | (t.tm_min << 5) | (t.tm_sec // 2)
    fdate = ((t.tm_year - 1980) << 9) | (t.tm_mon << 5) | t.tm_mday
    now = struct.pack("<10sHH", b"\0" * 10, ftime, fdate)
    free_cl = 2
    nfiles = 0

    def store(fdata):
        nonlocal free_cl
        ncl = (len(fdata) + SPC * SECTOR - 1) // (SPC * SECTOR)
        if free_cl + ncl > CLUSTERS + 2:
            sys.exit("The files do not fit in 720 KB")
        start = free_cl if ncl else 0
        for c in range(ncl):
            cl = free_cl + c
            fat[cl] = cl + 1 if c < ncl - 1 else 0xFFF
            pos = (DATA_SEC + (cl - 2) * SPC) * SECTOR
            piece = fdata[c * SPC * SECTOR:(c + 1) * SPC * SECTOR]
            img[pos:pos + len(piece)] = piece
        free_cl += ncl
        return start

    def dir_entry(name, attr, meta, start, length):
        return struct.pack("<11sB14sHI", name, attr, meta or now, start, length)

    # the system first (the MSX-DOS boot looks for MSXDOS*.SYS), in the order
    # it had on the template disk
    for e in sorted((e for e in root_node.ents if e.name in SYSTEM_FILES and e.folder is None),
                    key=lambda e: e.orig_cl or 99999):
        e.start = store(e.fdata)

    def build(node, own_cl, parent):
        nonlocal nfiles
        ents = []
        if own_cl is not None:                     # subdirectory: "." and ".."
            ents.append(dir_entry(b".          ", 0x10, None, own_cl, 0))
            ents.append(dir_entry(b"..         ", 0x10, None, parent, 0))
        for e in node.ents:
            if e.attr & 0x08:                   # volume name
                ents.append(dir_entry(e.name, e.attr, e.meta, 0, 0))
            elif e.folder is not None:
                length = (2 + e.folder.n_entries() + 1) * 32
                start = store(bytes(length))      # reserve the folder clusters
                store_at(start, build(e.folder, start, own_cl or 0))
                ents.append(dir_entry(e.name, e.attr, e.meta, start, 0))
            else:
                if e.start is None:
                    e.start = store(e.fdata)
                ents.append(dir_entry(e.name, e.attr, e.meta, e.start, len(e.fdata)))
                nfiles += 1
        return b"".join(ents)

    def store_at(start, content):
        pos = (DATA_SEC + (start - 2) * SPC) * SECTOR      # contiguous clusters
        img[pos:pos + len(content)] = content

    r = build(root_node, None, 0)
    root[:len(r)] = r
    fatb = bytearray(FAT_SET * SECTOR)
    for n in range(0, len(fat) - 1, 2):
        a, b = fat[n], fat[n + 1]
        fatb[n * 3 // 2:n * 3 // 2 + 3] = bytes([a & 255, (a >> 8) | ((b & 15) << 4), b >> 4])
    for k in range(NFAT):
        p = (1 + k * FAT_SET) * SECTOR
        img[p:p + len(fatb)] = fatb
    p = (1 + NFAT * FAT_SET) * SECTOR
    img[p:p + len(root)] = root
    open(output, "wb").write(img)
    used = (free_cl - 2) * SPC * SECTOR
    np = sum(1 for _ in walk_tree(root_node)) - 1
    extra = f" ({np} folders)" if np else ""
    print(f"{output}: {nfiles} files{extra}, {used // 1024} KB used out of {CLUSTERS * SPC // 2} KB")


def walk_tree(node):
    yield node
    for e in node.ents:
        if e.folder is not None:
            yield from walk_tree(e.folder)


if __name__ == "__main__":
    main()
