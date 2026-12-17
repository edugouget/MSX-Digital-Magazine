#!/usr/bin/env python3
"""
simulator.py - tests the magazine (MAGAZINE.COM) without an MSX: emulates
the Z80 and the essentials of the V9938/V9958 VDP (SCREEN 7 with 2 pages
and SCREEN 12), of the BIOS (through CALSLT/RDSLT), of MSX-DOS 2 (handle
functions) and of the Memory Mapper, reading the files from inside the .DSK
image. Saves a PNG at every awaited key and shows the CPU time and the
bytes read from the disk.

Usage:
    pip install z80 pillow numpy
    python3 simulator.py MAGAZINE.DSK FONT.ROM output/ "ENTER,DOWN,ENTER,RIGHT,ESC"
          [--mapper 256]     (KB of Memory Mapper; 0 = no mapper)
          [--no-bat]         (does not simulate MAG.BAT)
          [--dos1]           (MSX-DOS 1: files through FCBs, no mapper,
                              MAG.BAT = MAGAZINE / RETURN)
          [--vram 64]        (KB of VRAM; the default is 128)
          [--write-protect]  (the disk is write-protected)
          [--add FILE]       (puts a file from the PC in the root of the disk;
                              can be repeated)
          [--save-to DIR]    (at the end, saves in DIR the files the magazine
                              wrote, e.g. BOOKMARK.DAT)

The simulated disk keeps what the magazine writes from one run of MAG.BAT
to the next (the .DSK file itself is never changed).

The VDP follows the ROM: with an MSX2 ROM (version 1 at 002Dh) it is a
V9938 (no YJK); with an MSX2+ one it is a V9958.

By default the simulator plays the role of MAG.BAT: when the magazine quits
asking for a program (variables MAGPROG/MAGRET), it shows the command and
opens the magazine again, with the same environment variables.

FONT.ROM = any MSX main ROM (e.g. C-BIOS) - only the character font is
used. Keys: ENTER ESC UP DOWN LEFT RIGHT SPACE TAB or a letter; joystick
(port 1): JUP JDOWN JLEFT JRIGHT JA JB (buttons A and B). A key ending in
"!" is pressed right away, while the magazine is still pre-drawing the next
page (tests the interruption).
"""
import os
import random
import struct
import sys

import numpy as np
import z80
from PIL import Image

JOY_DIR = {"JUP": 1, "JRIGHT": 3, "JDOWN": 5, "JLEFT": 7}
JOY_BOT = {"JA": 1, "JB": 3}            # GTTRIG 1 = button A, 3 = button B (port 1)
KEY_CODES = {"TAB": 9, "ENTER": 13, "ESC": 27, "RIGHT": 0x1C, "LEFT": 0x1D, "UP": 0x1E,
          "DOWN": 0x1F, "SPACE": 32}


WRITTEN = set()                         # disk keys written by the magazine


def read_dsk(fpath):
    d = open(fpath, "rb").read()
    bps, spc, res, nfat, nroot, tot, med, spf = struct.unpack_from("<HBHBHHBH", d, 11)
    fat = d[res * bps:(res + spf) * bps]
    root = (res + nfat * spf) * bps
    fdata = root + nroot * 32
    files = {}

    def chain(cl):
        buf = bytearray()
        while 2 <= cl < 0xFF0:
            p = fdata + (cl - 2) * spc * bps
            buf += d[p:p + spc * bps]
            o = cl * 3 // 2
            v = fat[o] | (fat[o + 1] << 8)
            cl = (v >> 4) if cl & 1 else (v & 0xFFF)
        return buf

    def directory(block, prefix):
        # keys: b"NAME    EXT" in the root, b"FOLDER\\NAME    EXT" in folders
        for i in range(0, len(block) - 31, 32):
            e = block[i:i + 32]
            if e[0] == 0:
                break
            if e[0] == 0xE5 or e[0] == ord("."):
                continue
            name = bytes(e[0:11])
            cl, length = struct.unpack_from("<HI", e, 26)
            if e[11] & 0x10:
                folder = (name[:8].strip() + (b"." + name[8:].strip() if name[8:].strip() else b""))
                directory(chain(cl), prefix + folder + b"\\")
            else:
                files[prefix + name] = bytes(chain(cl)[:length])

    directory(d[root:root + nroot * 32], b"")
    return files


def dos_key(fpath):
    """MSX-DOS path (FOLDER\\FILE.EXT, accepts . and ..) -> disk key."""
    parts = []
    for p in fpath.upper().replace("/", "\\").split("\\"):
        if p in ("", "."):
            continue
        if p == "..":
            if parts:
                parts.pop()
            continue
        parts.append(p)
    if not parts:
        return b""
    n, _, e = parts[-1].partition(".")
    name = n.ljust(8).encode("latin-1") + e.ljust(3).encode("latin-1")
    return b"".join(p.encode("latin-1") + b"\\" for p in parts[:-1]) + name


class VDP:
    def __init__(self, v9958=True):
        self.v9958 = v9958
        self.vram = bytearray(0x20000)
        self.reg = [0] * 64
        self.pal = [(0, 0, 0)] * 16
        self.latch = None
        self.addr = 0
        self.pal_lat = None
        self.mode = 0
        self.on_flip = None

    def out(self, port, v):
        if port == 0x98:
            self.vram[self.addr] = v
            self.addr = (self.addr + 1) & 0x1FFFF
        elif port == 0x99:
            if self.latch is None:
                self.latch = v
                return
            lo, self.latch = self.latch, None
            if v & 0x80:
                self.wreg(v & 0x3F, lo)
                if (v & 0x3F) == 2 and self.on_flip:
                    self.on_flip()
            else:
                self.addr = ((self.reg[14] & 7) << 14) | ((v & 0x3F) << 8) | lo
        elif port == 0x9A:
            if self.pal_lat is None:
                self.pal_lat = v
                return
            rb, self.pal_lat = self.pal_lat, None
            i = self.reg[16] & 15
            self.pal[i] = ((rb >> 4) & 7, v & 7, rb & 7)
            self.reg[16] = (i + 1) & 15
        elif port == 0x9B:
            r = self.reg[17] & 0x3F
            if r != 17:
                self.wreg(r, v)
            if not self.reg[17] & 0x80:
                self.reg[17] = (self.reg[17] & 0xC0) | ((r + 1) & 0x3F)

    def inp(self, port):
        if port == 0x98:
            v = self.vram[self.addr]
            self.addr = (self.addr + 1) & 0x1FFFF
            return v
        if port == 0x99:
            self.latch = None
        return 0

    def wreg(self, r, v):
        if r in (25, 26, 27) and not self.v9958:
            return                      # V9958-only registers
        self.reg[r] = v
        if r == 46 and (v & 0xF0) == 0xC0:
            self.hmmv()

    def hmmv(self):
        g = lambda a: self.reg[a] | (self.reg[a + 1] << 8)
        dx, dy, nx, ny = g(36) & 511, g(38) & 1023, g(40) & 1023, g(42) & 1023
        nx = nx or 512
        ny = ny or 1024
        c = self.reg[44]
        if self.mode == 7:
            for y in range(dy, dy + ny):
                for x in range(dx // 2, (dx + nx) // 2):
                    self.vram[(y * 256 + x) & 0x1FFFF] = c
        else:
            for y in range(dy, dy + ny):
                for x in range(dx, dx + nx):
                    self.vram[(y * 256 + x) & 0x1FFFF] = c

    def image(self):
        base = 0x10000 if (self.mode == 7 and self.reg[2] & 0x20) else 0
        v = np.frombuffer(bytes(self.vram[base:base + 256 * 212]), dtype=np.uint8).reshape(212, 256)
        if self.mode == 8 and self.reg[25] & 8:
            v = v.astype(int)
            ys = v >> 3
            lo = v & 7
            k = (lo[:, 0::4] | (lo[:, 1::4] << 3))
            j = (lo[:, 2::4] | (lo[:, 3::4] << 3))
            k = np.where(k > 31, k - 64, k).repeat(4, axis=1)
            j = np.where(j > 31, j - 64, j).repeat(4, axis=1)
            r = np.clip(ys + j, 0, 31)
            g = np.clip(ys + k, 0, 31)
            b = np.clip((5 * ys - 2 * j - k) // 4, 0, 31)
            rgb = (np.stack([r, g, b], -1) * 255 // 31).astype(np.uint8)
            return Image.fromarray(rgb).resize((512, 424), Image.NEAREST)
        if self.mode == 8:              # SCREEN 8: GGGRRRBB
            v = v.astype(int)
            g, r, b = (v >> 5) & 7, (v >> 2) & 7, v & 3
            rgb = np.stack([r * 255 // 7, g * 255 // 7, b * 255 // 3], -1).astype(np.uint8)
            return Image.fromarray(rgb).resize((512, 424), Image.NEAREST)
        pal = np.array([[c * 255 // 7 for c in p] for p in self.pal], dtype=np.uint8)
        idx = np.empty((212, 512), dtype=np.uint8)
        idx[:, 0::2] = v >> 4
        idx[:, 1::2] = v & 15
        return Image.fromarray(pal[idx]).resize((512, 424), Image.NEAREST)


class MSX:
    TPA_SEGS = 4            # segments 0-3 = DOS TPA
    SYS_SEGS = 2            # used by the system

    def __init__(self, dsk, rom, output, keys, mapper_kb=256, env=None, ntela=0,
                 disk=None, dos1=False, vram_kb=128, wprot=False):
        self.m = z80.Z80Machine()
        self.mem = self.m.memory
        self.rom = open(rom, "rb").read()
        self.vdp = VDP(v9958=self.rom[0x2D] >= 2)
        self.vdp.on_flip = self.page_flipped
        self.disk = disk if disk is not None else read_dsk(dsk)
        self.dos1 = dos1
        self.wprot = wprot
        self.defer = 0                  # DOS 2 disk error routine (_DEFER)
        self.abort = 0                  # DOS 2 abort routine (_DEFAB)
        self.dta = 0x80
        if dos1:
            mapper_kb = 0
        self.output = output
        self.keys = keys            # list shared between runs
        self.ntela = ntela
        self.env = env if env is not None else {}
        self.handles = {}
        self.opened = []               # paths asked from DOS (for tests)
        self.next_handle = 5
        self.ticks = 0
        self.t_key = 0
        self.t_flip = None
        self.bytes_read = 0
        self.cur_key = None
        self.end = False
        self.log = []
        cg = self.rom[4] | (self.rom[5] << 8)
        self.mem[0xF91F] = 0
        self.mem[0xF920] = cg & 255
        self.mem[0xF921] = cg >> 8
        self.mem[0xFFE7] = 0x08
        self.mem[0xFFE8] = 0x02
        self.mem[0xFAFC] = {128: 0x04, 64: 0x02, 16: 0x00}[vram_kb]   # MODE
        # Memory Mapper
        self.nseg = mapper_kb // 16
        self.segs = [bytearray(0x4000) for _ in range(self.nseg)]
        self.p2 = 2
        self.free_segs = list(range(self.TPA_SEGS + self.SYS_SEGS, self.nseg))
        self.mem[0xFB20] = 1 if self.nseg else 0
        self.tab = 0xF100
        # real RAM does not come cleared: fill the TPA and the segments with garbage
        rnd = random.Random(1234)
        self.mem[0x0100:0xD000] = bytes(rnd.getrandbits(8) for _ in range(0xD000 - 0x100))
        for sg in self.segs:
            sg[:] = bytes(rnd.getrandbits(8) for _ in range(0x4000))
        top = 0xD600 if dos1 else 0xD800   # DOS 1 with 64 KB: smaller TPA
        self.mem[0x0006] = top & 255   # top of the TPA (DOS stack)
        self.mem[0x0007] = top >> 8
        com = self.disk[b"MAGAZINECOM"]
        self.mem[0x100:0x100 + len(com)] = com
        self.routines = {0x0005: self.bdos, 0x000C: self.rdslt, 0x001C: self.calslt,
                        0xFFCA: self.extbio, self.tab: self.all_seg,
                        self.tab + 0x24: self.put_p2, self.tab + 0x27: self.get_p2}
        self.bios = {0x5F: self.chgmod, 0x9F: self.chget, 0x41: None, 0x44: None,
                     0x156: None, 0x141: None, 0xB7: self.breakx, 0xD5: self.gtstck,
                     0xD8: self.gttrig}
        self.pend = None                # keyboard key waiting for CHGET
        self.fast = False
        self.joy_dir, self.joy_bot, self.joy_active = 0, 0, False
        for a in self.routines:
            self.mem[a] = 0xC9
            self.m.set_breakpoint(a)
        self.m.set_breakpoint(0x0000)
        self.mem[self.DEFER_RET] = 0xC9
        self.m.set_breakpoint(self.DEFER_RET)
        self.routines[self.DEFER_RET] = self.defer_ret
        self.m.sp = top
        self.push(0x0000)
        self.m.pc = 0x100
        self.m.set_output_callback(lambda p, v: self.vdp.out(p & 0xFF, v))
        self.m.set_input_callback(lambda p: self.vdp.inp(p & 0xFF))

    # ---------------------------------------------------------------
    def now(self):
        return self.ticks      # precision of 1 video frame (~20 ms)

    def page_flipped(self):
        if self.t_flip is None:
            self.t_flip = self.now()

    DEFER_RET = 0xF0F0                  # where the _DEFER routine returns

    def disk_error(self, code):
        """DOS 2: disk error during a function. Calls the program's _DEFER
        routine; its answer 1 (abort) goes to the _DEFAB routine and, if
        that returns, the program ends. do_ret jumps to the top of the stack."""
        if not self.defer:
            print(f"  DOS: disk error {code:02X}h - system prompt Abort/Retry/Ignore"
                  " (invisible on the magazine screen)")
            self.end = True
            return
        self.m.a, self.m.b, self.m.c = code, 0, 1
        self.push(self.DEFER_RET)
        self.push(self.defer)

    def defer_ret(self):
        a = self.m.a
        print(f"  DOS: _DEFER routine answered {a}"
              f" ({ {0: 'system', 1: 'abort', 2: 'retry', 3: 'ignore'}.get(a, '?') })")
        if a != 1 or not self.abort:
            self.end = True
            return
        self.push(0x0000)               # if the abort routine returns: end
        self.push(self.abort)
        self.m.a, self.m.b = 0x9F, 0xF8 # .ABORT, write-protected disk

    def push(self, v):
        self.m.sp = (self.m.sp - 2) & 0xFFFF
        self.mem[self.m.sp] = v & 255
        self.mem[self.m.sp + 1] = v >> 8

    def check_stack(self, ctx):
        # Interrupts, BDOS and EXTBIO put the disk ROM in page 1
        # and the cache uses page 2: the stack must be in page 3.
        if self.m.sp < 0xC000:
            raise RuntimeError(f"ERROR: stack at {self.m.sp:04X}h (outside page 3) "
                               f"during {ctx} - would hang on a real MSX")

    def do_ret(self):
        sp = self.m.sp
        self.m.pc = self.mem[sp] | (self.mem[sp + 1] << 8)
        self.m.sp = (sp + 2) & 0xFFFF

    def rdslt(self):
        self.m.a = self.rom[self.m.hl]

    def calslt(self):
        fn = self.bios.get(self.m.ix, "x")
        if fn == "x":
            raise RuntimeError(f"BIOS {self.m.ix:04X} not emulated")
        if fn:
            fn()

    def chgmod(self):
        self.vdp.mode = self.m.a

    def queue_next(self, pending):
        g = self.mem[0xF3FA] | self.mem[0xF3FB] << 8
        p = g + (1 if pending else 0)
        self.mem[0xF3F8] = p & 255
        self.mem[0xF3F9] = p >> 8

    # The magazine waits for a key in a loop: BREAKX, keyboard buffer, joystick.
    # The call to BREAKX is the "waiting for a key" moment: take the screenshot
    # and deliver the next key of the list (in the buffer or on the joystick).
    def breakx(self):
        self.m.f &= ~1
        if self.joy_active:              # release the joystick before the next one
            self.joy_dir = self.joy_bot = 0
            self.joy_active = False
            return
        if self.pend is not None:
            return
        self.wait_key()

    def gtstck(self):
        self.m.a = self.joy_dir if self.m.a == 1 else 0
        if self.m.a:
            self.queue_next(self.fast)

    def gttrig(self):
        self.m.a = 0xFF if (self.joy_bot and self.m.a == self.joy_bot) else 0
        if self.m.a:
            self.queue_next(self.fast)

    def chget(self):
        if self.pend is None:
            raise RuntimeError("CHGET with no key in the buffer")
        self.m.a, self.pend = self.pend, None
        self.queue_next(self.fast)

    def wait_key(self):
        now = self.now()
        if self.cur_key is not None:
            ms = lambda t: (t - self.t_key) / 3579.545
            txt = f"{self.cur_key:6s} ready for another key in {ms(now):7.1f} ms"
            if self.t_flip is not None:
                txt += f" | page shown in {ms(self.t_flip):7.1f} ms"
            txt += f" | disk: {self.bytes_read:6d} bytes"
            self.log.append(txt)
            print("   ", txt)
        name = os.path.join(self.output, f"screen{self.ntela:02d}.png")
        self.vdp.image().save(name)
        self.ntela += 1
        if not self.keys:
            raise StopIteration
        t = self.keys.pop(0)
        self.cur_key = t
        self.fast = bool(self.keys and self.keys[0].endswith("!"))
        t = t.rstrip("!")
        print(f"  {name}  -> key {t}")
        if t in JOY_DIR or t in JOY_BOT:
            self.joy_dir = JOY_DIR.get(t, 0)
            self.joy_bot = JOY_BOT.get(t, 0)
            self.joy_active = True
            self.queue_next(False)
        else:
            self.pend = KEY_CODES.get(t, ord(t[0]))
            self.queue_next(True)
        self.t_key = self.now()
        self.t_flip = None
        self.bytes_read = 0

    # --- Memory Mapper -----------------------------------------------
    def extbio(self):
        if self.m.de == 0x0402 and self.nseg:
            self.m.a = self.nseg
            self.m.hl = self.tab

    def all_seg(self):
        if self.free_segs:
            self.m.a = self.free_segs.pop(0)
            self.m.f &= ~1
        else:
            self.m.f |= 1

    def put_p2(self):
        n = self.m.a
        if n == self.p2:
            return
        self.segs[self.p2][:] = self.mem[0x8000:0xC000]
        self.mem[0x8000:0xC000] = self.segs[n]
        self.p2 = n

    def get_p2(self):
        self.m.a = self.p2

    # --- MSX-DOS 1 (FCB) ---------------------------------------------
    def bdos1(self):
        m, mem = self.m, self.mem
        f, a = m.c, m.de
        name = bytes(mem[a + 1:a + 12]).upper()
        le32 = lambda p: mem[p] | mem[p + 1] << 8 | mem[p + 2] << 16 | mem[p + 3] << 24

        def p32(p, v):
            mem[p:p + 4] = bytes([v & 255, v >> 8 & 255, v >> 16 & 255, v >> 24 & 255])

        if f in (0x0F, 0x10, 0x13, 0x16, 0x26, 0x27) and 0x4000 <= a < 0x8000:
            print(f"  WARNING: FCB in page 1 ({a:04X}h)")
        if f == 0x00:
            self.end = True
        elif f == 0x09:
            self.strout()
        elif f in (0x0F, 0x16):         # open / create
            txt = (name[:8].strip() + b"." + name[8:].strip()).decode("latin-1")
            self.opened.append(txt)
            if f == 0x16 and self.wprot:
                print(f"  DOS1: {txt} not written (write-protected disk)")
                m.a = 0xFF
                return
            if f == 0x16:
                self.disk[name] = b""
                print(f"  DOS1: writes {txt}")
            if name in self.disk:
                mem[a + 12:a + 14] = b"\0\0"
                mem[a + 14], mem[a + 15] = 128, 0
                p32(a + 16, len(self.disk[name]))
                m.a = 0
            else:
                print(f"  DOS: file not found: {txt}")
                m.a = 0xFF
        elif f == 0x10:
            m.a = 0
        elif f == 0x6F:                 # does not exist on DOS 1: A=0, B unchanged
            m.a = 0
        elif f == 0x13:
            if self.wprot:
                m.a = 0xFF
                return
            m.a = 0 if self.disk.pop(name, None) is not None else 0xFF
        elif f == 0x1A:
            self.dta = a
        elif f in (0x26, 0x27):
            rs = (mem[a + 14] | mem[a + 15] << 8) or 128
            rr, n = le32(a + 33), m.hl
            fdata, pos = self.disk[name], le32(a + 33) * rs
            if f == 0x27:
                wanted = fdata[pos:pos + n * rs]
                nrec = (len(wanted) + rs - 1) // rs
                wanted = wanted.ljust(nrec * rs, b"\0")
                mem[self.dta:self.dta + len(wanted)] = wanted
                self.bytes_read += len(wanted)
                m.a = 0 if nrec == n else 1
            else:
                fresh = bytearray(fdata.ljust(pos, b"\0"))
                fresh[pos:pos + n * rs] = bytes(mem[self.dta:self.dta + n * rs])
                self.disk[name] = bytes(fresh)
                WRITTEN.add(name)
                p32(a + 16, len(fresh))
                nrec, m.a = n, 0
            p32(a + 33, rr + nrec)
            m.hl = nrec
        else:
            raise RuntimeError(f"ERROR: function {f:02X}h called on MSX-DOS 1 (does not exist)")

    # --- MSX-DOS 2 ---------------------------------------------------
    def bdos(self):
        m, mem = self.m, self.mem
        f = m.c
        if self.dos1:
            return self.bdos1()
        if f == 0x6F:
            m.a, m.b, m.c = 0, 2, 0x31
        elif f in (0x00, 0x62):
            self.end = True
        elif f == 0x09:
            self.strout()
        elif f == 0x63:
            self.abort = m.de
            m.a = 0
        elif f == 0x64:                 # _DEFER
            self.defer = m.de
            m.a = 0
        elif f == 0x44:                 # _CREATE
            txt = self.str_mem(m.de)
            if self.wprot:
                print(f"  DOS: {txt} not written (write-protected disk)")
                return self.disk_error(0xF8)
            dkey = dos_key(txt)
            self.disk[dkey] = b""
            WRITTEN.add(dkey)
            print(f"  DOS: writes {txt}")
            h = self.next_handle
            self.next_handle += 1
            self.handles[h] = [b"", 0, dkey]
            m.a, m.b = 0, h
        elif f == 0x49:                 # _WRITE
            h = self.handles[m.b]
            data = bytes(mem[m.de:m.de + m.hl])
            h[0] = h[0][:h[1]] + data
            h[1] += len(data)
            self.disk[h[2]] = h[0]
            m.a = 0
        elif f == 0x43:
            dkey = dos_key(self.str_mem(m.de))
            self.opened.append(self.str_mem(m.de))
            if dkey not in self.disk:
                print(f"  DOS: file not found: {self.str_mem(m.de)}")
            if dkey in self.disk:
                h = self.next_handle
                self.next_handle += 1
                self.handles[h] = [self.disk[dkey], 0]
                m.a, m.b = 0, h
            else:
                m.a = 0xD7
        elif f == 0x6B:                 # _GENV
            name = self.str_mem(m.hl).upper()
            v = self.env.get(name, "").encode()[:m.b - 1]
            mem[m.de:m.de + len(v) + 1] = v + b"\0"
            m.a = 0
        elif f == 0x6C:                 # _SENV (empty value deletes)
            name, v = self.str_mem(m.hl).upper(), self.str_mem(m.de)
            if v:
                self.env[name] = v
            else:
                self.env.pop(name, None)
            m.a = 0
        elif f == 0x45:
            self.handles.pop(m.b, None)
            m.a = 0
        elif f == 0x48:
            fdata, pos = self.handles[m.b]
            piece = fdata[pos:pos + m.hl]
            mem[m.de:m.de + len(piece)] = piece
            self.handles[m.b][1] = pos + len(piece)
            self.bytes_read += len(piece)
            m.hl = len(piece)
            m.a = 0 if piece else 0xC7
        elif f == 0x4A:
            h = self.handles[m.b]
            offs = (m.de << 16) | m.hl
            base = {0: 0, 1: h[1], 2: len(h[0])}[m.a]
            h[1] = base + offs
            m.de, m.hl = h[1] >> 16, h[1] & 0xFFFF
            m.a = 0
        else:
            raise RuntimeError(f"DOS {f:02X} not emulated")

    def strout(self):
        p, t = self.m.de, b""
        while self.mem[p] != ord("$") and len(t) < 200:
            t += bytes([self.mem[p]])
            p += 1
        print("  DOS prints:", t.decode("latin-1").strip())

    def str_mem(self, p):
        t = b""
        while self.mem[p]:
            t += bytes([self.mem[p]])
            p += 1
        return t.decode("latin-1")

    def execute(self, limit=600_000):
        for _ in range(limit):         # run() returns at every video frame
            self.m.ticks_to_stop = 10_000_000
            self.m.run()
            self.ticks += 10_000_000 - self.m.ticks_to_stop
            pc = self.m.pc
            if self.m.iff1:
                self.check_stack("an interrupt")
            if pc == 0x0000 or self.end:
                print("  program returned to MSX-DOS")
                return "end"
            if pc in self.routines:
                self.check_stack(f"call to {pc:04X}h")
                try:
                    self.routines[pc]()
                except StopIteration:
                    return "keys"
                self.do_ret()
        raise RuntimeError("timeout")


def main():
    args = sys.argv[1:]
    mapper = 256
    if "--mapper" in args:
        k = args.index("--mapper")
        mapper = int(args[k + 1])
        del args[k:k + 2]
    if len(args) < 4:
        sys.exit(__doc__)
    no_bat = "--no-bat" in args
    if no_bat:
        args.remove("--no-bat")
    dos1 = "--dos1" in args
    if dos1:
        args.remove("--dos1")
    vram = 128
    if "--vram" in args:
        k = args.index("--vram")
        vram = int(args[k + 1])
        del args[k:k + 2]
    wprot = "--write-protect" in args
    if wprot:
        args.remove("--write-protect")
    added = []
    while "--add" in args:
        k = args.index("--add")
        added.append(args[k + 1])
        del args[k:k + 2]
    save_to = None
    if "--save-to" in args:
        k = args.index("--save-to")
        save_to = args[k + 1]
        del args[k:k + 2]
    dsk, rom, output, keys = args[:4]
    disk = read_dsk(dsk)
    for f in added:
        disk[dos_key(os.path.basename(f))] = open(f, "rb").read()
    try:
        run(dsk, rom, output, keys, mapper, no_bat, dos1, vram, wprot, disk)
    finally:
        if save_to:
            os.makedirs(save_to, exist_ok=True)
            for k in sorted(WRITTEN):
                if k in disk:
                    n = k.split(b"\\")[-1]
                    fn = (n[:8].strip() + b"." + n[8:].strip()).decode("latin-1")
                    open(os.path.join(save_to, fn), "wb").write(disk[k])
                    print(f"  saved {fn} in {save_to}")


def run(dsk, rom, output, keys, mapper, no_bat, dos1, vram, wprot, disk):
    os.makedirs(output, exist_ok=True)
    keys = [t for t in keys.split(",") if t]
    # Simulates MAG.BAT: SET MAGBAT=1 / SET MAGPROG= / SET MAGRET= /
    # MAGAZINE / %MAGPROG% / %MAGRET%   (with --no-bat runs MAGAZINE alone)
    env, ntela = {}, 0
    if dos1:
        # MAG.BAT on DOS 1:  MAGAZINE / RETURN. The magazine writes RETURN.BAT
        # (program + MAG) and MAGPOS.DAT; the simulated disk keeps what
        # was written from one run to the next.
        while True:
            msx = MSX(dsk, rom, output, keys, 0, None, ntela, disk, True, vram, wprot)
            reason = msx.execute()
            ntela = msx.ntela
            if reason != "end" or no_bat:
                break
            ret_bat = disk.get(b"RETURN  BAT")
            if ret_bat is None:
                print("  MAG.BAT: RETURN.BAT does not exist")
                break
            lines = [x for x in ret_bat.decode("latin-1").split("\r\n") if x.strip()]
            if not lines:
                print("  MAG.BAT: RETURN.BAT empty - end")
                break
            pos = disk.get(b"MAGPOS  DAT", b"").decode("latin-1")
            print(f"  RETURN.BAT runs: {lines[0]}  (MAGPOS.DAT={pos!r})")
            if lines[0].upper().startswith("BASIC"):
                print("  (CALL SYSTEM goes back to the prompt; the user types MAG)")
            elif lines[-1].upper() != "MAG":
                break
            print("  MAG again: the magazine reopens")
        return
    while True:
        if not no_bat:
            env["MAGBAT"] = "1"
            env.pop("MAGPROG", None)
            env.pop("MAGRET", None)
        msx = MSX(dsk, rom, output, keys, mapper, env, ntela, disk, vram_kb=vram,
                  wprot=wprot)
        reason = msx.execute()
        ntela = msx.ntela
        if reason != "end" or no_bat:
            break
        if env.get("MAGPROG"):
            print(f"  MAG.BAT runs: {env['MAGPROG']}  (MAGPOS={env.get('MAGPOS', '')!r})")
        if env.get("MAGRET", "").upper() != "MAG":
            break
        print("  MAG.BAT calls MAG again: the magazine reopens")


if __name__ == "__main__":
    main()
