#!/usr/bin/env python3
"""Render the README hero and divider as dithered pixel art: readme_art.py <output dir> (normally .github/assets)."""

import base64
import math
import os
import struct
import sys
import zlib

CELL = 3
INK = "#e4e4e7"
OK = "#8fd46d"
FAIL = "#f26b78"
MID = "#8b8b93"

# a 4x4 ordered dither threshold map
BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


def threshold(x, y):
    return (BAYER[y % 4][x % 4] + 0.5) / 16


def shade(value, stops, x, y):
    v = max(0.0, min(1.0, value)) * (len(stops) - 1)
    i = min(int(v), len(stops) - 2)
    return stops[i + 1] if v - i > threshold(x, y) else stops[i]


def noise(seed):
    state = seed & 0xFFFFFFFF

    def step():
        nonlocal state
        state = (state * 1664525 + 1013904223) & 0xFFFFFFFF
        return state / 4294967296

    return step


class Palette:
    def __init__(self):
        self.colors, self.index = [], {}

    def __call__(self, color):
        if color not in self.index:
            self.index[color] = len(self.colors)
            self.colors.append(color)
        return self.index[color]


def rgb(color):
    return bytes(int(color[i:i + 2], 16) for i in (1, 3, 5))


def png(grid, palette):
    height, width = len(grid), len(grid[0])
    raw = bytearray()
    for row in grid:
        raw += b"\0" + bytes(row)

    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data))

    header = struct.pack(">IIBBBBB", width, height, 8, 3, 0, 0, 0)
    plte = b"".join(rgb(c) for c in palette.colors)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header) + chunk(b"PLTE", plte) + chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + chunk(b"IEND", b"")


def data_uri(grid, palette):
    return "data:image/png;base64," + base64.b64encode(png(grid, palette)).decode()


GLYPHS = {
    ">": ["100", "010", "001", "010", "100"],
    "_": ["000", "000", "000", "000", "111"],
    "s": ["000", "011", "100", "001", "110"],
    "w": ["00000", "10001", "10101", "10101", "01010"],
    "i": ["010", "000", "010", "010", "010"],
    "f": ["011", "010", "111", "010", "010"],
    "t": ["010", "111", "010", "010", "011"],
    "b": ["100", "110", "101", "101", "110"],
    "u": ["000", "101", "101", "101", "111"],
    "l": ["010", "010", "010", "010", "011"],
    "d": ["001", "011", "101", "101", "011"],
    "g": ["000", "011", "101", "011", "110"],
    "p": ["000", "110", "101", "110", "100"],
    "-": ["000", "000", "111", "000", "000"],
    " ": ["000", "000", "000", "000", "000"],
}


def hero(out):
    width, height = 900, 340
    cols, rows = width // CELL, height // CELL
    pal = Palette()
    sky = ["#050506", "#0b0b0d", "#131316", "#1c1c20"]
    ghost = "#26262b"
    rnd = noise(0x7E77)
    grid = [[0] * cols for _ in range(rows)]
    for y in range(rows):
        for x in range(cols):
            dx, dy = (x - cols * 0.5) / cols, (y - rows * 0.34) / rows
            glow = 1 - min(1, math.hypot(dx * 1.3, dy * 1.9) * 1.55)
            grid[y][x] = pal(shade(0.12 + glow * 0.8, sky, x, y))

    # keep the scrolling text off the title and tagline under the tower
    def clear(x, y):
        return y < rows * 0.6 or x < cols * 0.2 or x > cols * 0.8

    # faint block output down both sides, the way a long session scrolls past
    for side in (0, 1):
        y = 4
        while y < rows - 6:
            lines = 2 + int(rnd() * 5)
            x0 = 6 + int(rnd() * 8) if side == 0 else cols - 92 + int(rnd() * 8)
            rule = OK if rnd() > 0.25 else FAIL
            for line in range(lines):
                yy = y + line * 3
                if yy >= rows - 4:
                    break
                length = 18 + int(rnd() * 58)
                x = x0 + 4
                while x < x0 + 4 + length:
                    word = 2 + int(rnd() * 9)
                    for k in range(word):
                        if x + k < cols and rnd() > 0.18 and clear(x + k, yy):
                            grid[yy][x + k] = pal(ghost)
                    x += word + 1 + int(rnd() * 2)
                if clear(x0, yy):
                    grid[yy][x0] = pal(rule if line == 0 else ghost)
                    grid[yy][x0 + 1] = pal(rule if line == 0 else ghost)
            y += lines * 3 + 4

    uri = data_uri(grid, pal)

    # four blocks stacked back to front, like the icon
    card_w, card_h, step = 78, 34, 5
    cx, base = cols // 2 + 8, 26
    tower = []
    for i, tone in enumerate(["#3a3a40", "#55555c", "#76767e", "#141417"]):
        depth = 3 - i
        x = cx - card_w // 2 - depth * step
        y = base - depth * step
        tower.append((x, y, tone, i == 3))

    def rect(x, y, w, h, fill, extra=""):
        return f'<rect x="{x * CELL}" y="{y * CELL}" width="{w * CELL}" height="{h * CELL}" fill="{fill}"{extra}/>'

    parts = []
    for x, y, tone, front in tower:
        r = 4
        parts.append(rect(x + r, y, card_w - 2 * r, card_h, tone))
        parts.append(rect(x, y + r, card_w, card_h - 2 * r, tone))
        parts.append(rect(x + 1, y + 2, card_w - 2, card_h - 4, tone))
        parts.append(rect(x + 2, y + 1, card_w - 4, card_h - 2, tone))
        if front:
            edge = "#34343a"
            parts.append(rect(x + r, y, card_w - 2 * r, 1, edge))
            parts.append(rect(x + r, y + card_h - 1, card_w - 2 * r, 1, edge))
            parts.append(rect(x, y + r, 1, card_h - 2 * r, edge))
            parts.append(rect(x + card_w - 1, y + r, 1, card_h - 2 * r, edge))

    fx, fy = tower[-1][0], tower[-1][1]

    def glyph_rects(text, gx, gy, scale, fill):
        out = []
        for ch in text:
            pattern = GLYPHS[ch]
            for row, bits in enumerate(pattern):
                for col, bit in enumerate(bits):
                    if bit == "1":
                        out.append(rect(gx + col * scale, gy + row * scale, scale, scale, fill))
            gx += (len(pattern[0]) + 1) * scale
        return out

    def advance(text):
        return sum(len(GLYPHS[ch][0]) + 1 for ch in text)

    parts += glyph_rects(">", fx + 7, fy + 9, 3, INK)
    cursor = f'<g class="blink">{rect(fx + 19, fy + 21, 8, 3, INK)}</g>'

    command = "swift build"
    typed = glyph_rects(command, fx + 30, fy + 13, 1, "#a1a1aa")
    type_w = advance(command) * CELL
    # one character per step, held, then cleared for the next loop
    widths = [0, 0] + [advance(command[: n + 1]) * CELL for n in range(len(command))] + [type_w, 0]
    times = [0, 0.12] + [0.12 + (n + 1) * 0.38 / len(command) for n in range(len(command))] + [0.92, 1]
    parts.append(
        f'<clipPath id="type"><rect class="m" x="{(fx + 30) * CELL}" y="{(fy + 12) * CELL}" width="0" height="{8 * CELL}">'
        f'<animate attributeName="width" values="{";".join(str(w) for w in widths)}" '
        f'keyTimes="{";".join(f"{t:.3f}" for t in times)}" dur="6s" calcMode="discrete" repeatCount="indefinite"/>'
        f'</rect></clipPath>'
    )
    parts.append(f'<g clip-path="url(#type)">{"".join(typed)}</g>')
    dot = rect(fx + 30, fy + 22, 2, 2, OK, ' class="done"')
    duration = rect(fx + 34, fy + 22, 12, 2, "#3f3f46", ' class="done"')

    back = []
    for i, (x, y, _, front) in enumerate(tower[:-1]):
        back.append(rect(x + 3, y + 3, 2, 2, [OK, FAIL, OK][i], f' class="s s{i}"'))

    svg = f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {width} {height}" width="{width}" height="{height}" role="img" aria-label="Turm. A terminal that keeps every command in its own block.">
<style>
.px{{image-rendering:crisp-edges;image-rendering:pixelated}}
.blink{{animation:blink 1.1s steps(1,end) infinite}}
@keyframes blink{{0%,55%{{opacity:1}}56%,100%{{opacity:0}}}}
.done{{animation:done 6s steps(1,end) infinite}}
@keyframes done{{0%,54%{{opacity:0}}55%,92%{{opacity:1}}93%,100%{{opacity:0}}}}
.s{{animation:pulse 4.5s ease-in-out infinite}}
.s1{{animation-delay:-1.5s}}.s2{{animation-delay:-3s}}
@keyframes pulse{{0%,100%{{opacity:.35}}50%{{opacity:1}}}}
.t{{font-family:-apple-system,BlinkMacSystemFont,"SF Pro Display","Helvetica Neue",Helvetica,Arial,sans-serif}}
.mono{{font-family:"SF Mono",ui-monospace,Menlo,Consolas,monospace}}
@media (prefers-reduced-motion:reduce){{.blink,.done,.s{{animation:none;opacity:1}}.m animate{{display:none}}}}
</style>
<defs><clipPath id="c"><rect width="{width}" height="{height}" rx="24"/></clipPath></defs>
<g clip-path="url(#c)" shape-rendering="crispEdges">
<image class="px" width="{width}" height="{height}" href="{uri}"/>
{"".join(parts)}
{"".join(back)}
{cursor}
{dot}{duration}
</g>
<text class="t" x="{width / 2}" y="{height - 82}" text-anchor="middle" font-size="64" font-weight="700" fill="#fafafa" letter-spacing="-1.5">Turm</text>
<text class="t" x="{width / 2}" y="{height - 46}" text-anchor="middle" font-size="19" fill="#a1a1aa">A terminal that keeps every command in its own block.</text>
</svg>
'''
    with open(os.path.join(out, "hero.svg"), "w") as handle:
        handle.write(svg)


def divider(out):
    width, height = 900, 40
    mid = height // 2
    dots = []
    # mid greys so the rule reads on github's light and dark pages
    for x in range(24, width - 24, 12):
        if abs(x + 1.5 - width / 2) < 30:
            continue
        tone = "#71717a" if abs(x - width / 2) > 70 else MID
        dots.append(f'<rect x="{x}" y="{mid - 1}" width="3" height="3" fill="{tone}"/>')
    prompt = []
    for row, bits in enumerate(GLYPHS[">"]):
        for col, bit in enumerate(bits):
            if bit == "1":
                prompt.append(f'<rect x="{width / 2 - 14 + col * 3}" y="{mid - 7 + row * 3}" width="3" height="3" fill="{MID}"/>')
    svg = f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {width} {height}" width="{width}" height="{height}" role="img" aria-label="">
<style>
.run{{animation:run 9s steps(64,end) infinite}}
@keyframes run{{0%{{transform:translateX(0)}}45%{{transform:translateX({width - 60}px)}}50%,100%{{transform:translateX({width - 60}px);opacity:0}}}}
.blink{{animation:blink 1.1s steps(1,end) infinite}}
@keyframes blink{{0%,55%{{opacity:1}}56%,100%{{opacity:0}}}}
@media (prefers-reduced-motion:reduce){{.run{{display:none}}.blink{{animation:none}}}}
</style>
<g shape-rendering="crispEdges">
{"".join(dots)}
{"".join(prompt)}
<rect class="blink" x="{width / 2 - 1}" y="{mid + 2}" width="12" height="3" fill="{MID}"/>
<g class="run"><rect x="24" y="{mid - 4}" width="6" height="9" fill="{OK}" opacity=".85"/></g>
</g>
</svg>
'''
    with open(os.path.join(out, "divider.svg"), "w") as handle:
        handle.write(svg)


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit("usage: readme_art.py <output dir>")
    os.makedirs(sys.argv[1], exist_ok=True)
    hero(sys.argv[1])
    divider(sys.argv[1])
