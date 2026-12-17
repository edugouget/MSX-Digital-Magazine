"""Fixed magazine palette (SCREEN 7) - must match 'palette' in magazine.asm."""

# (R, G, B) in VDP format: 0..7
MSX_PALETTE = [
    (0, 0, 0),  # 0 black
    (7, 7, 7),  # 1 white
    (7, 7, 6),  # 2 paper (cream)
    (2, 2, 2),  # 3 dark gray
    (4, 4, 4),  # 4 gray
    (6, 6, 6),  # 5 light gray
    (6, 1, 1),  # 6 red
    (3, 0, 0),  # 7 wine
    (1, 2, 6),  # 8 blue
    (1, 1, 3),  # 9 navy blue
    (1, 5, 1),  # 10 green
    (0, 2, 0),  # 11 dark green
    (7, 6, 2),  # 12 yellow
    (7, 4, 1),  # 13 orange
    (4, 2, 1),  # 14 brown
    (3, 5, 7),  # 15 sky blue
]


def level(v):
    """Converts 0..7 (VDP) to 0..255."""
    return (v * 255 + 3) // 7


RGB_PALETTE = [tuple(level(c) for c in rgb) for rgb in MSX_PALETTE]
