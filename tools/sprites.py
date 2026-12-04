"""BookSage pixel art: every icon in the app is drawn here, as a 12x12 grid of letters.

    python tools/sprites.py

writes lib/ui/sprites.g.dart (used by the Pix widget) and docs/sprites_preview.png.
Each letter is one colour from PALETTE; "." is transparent. Variants recolour a base sprite.
"""
import pathlib

PALETTE = {
    'o': 0x5B3A29,  # outline (same brown as the logo)
    'w': 0xFFFDF5, 'c': 0xFFF1D6,
    'k': 0xD9A877, 'K': 0xA8724A,
    'g': 0x9BDB8E, 'G': 0x5FAF6E, 'm': 0xD3F2CF,
    't': 0x7CCFB8, 'T': 0x4FA894,
    'p': 0xF7BED3, 'P': 0xE8869F, 'h': 0xFFB3C1,
    'y': 0xFFE07A, 'Y': 0xF2B544, 'n': 0xF4A261,
    'r': 0xF28B7A, 'R': 0xD0584C,
    'b': 0xA6D4F2, 'B': 0x6A9FD6,
    's': 0xC9D0CC, 'S': 0x8E9893,
}

S = {}

S['owl'] = """
............
.oo......oo.
.okooooooko.
.okkkkkkkko.
okwwwkkwwwko
okwowkkwowko
okwwwyywwwko
okkkkyykkkko
okccccccccko
.okccccccko.
..oooooooo..
...yy..yy...
"""
S['sprout'] = """
............
.oo......oo.
oggo....oggo
ogGgo..ogGgo
.oGGgooggGo.
..ooGGGGoo..
....oGGo....
.oooooooooo.
.orrrrrrrro.
..orRrrrro..
..orrrrrro..
...oooooo...
"""
S['leaf'] = """
........ooo.
......oogggo
.....ogggGgo
....oggGgggo
...oggGggggo
..oggGggggo.
..ogGggggo..
.ogGgggoo...
.oGgooo.....
oGoo........
o...........
............
"""
S['teacup'] = """
...s..s.....
....s..s....
...s..s.....
oooooooooo..
ogggGGgggo..
owwwwwwwwooo
owwpwwpwwo.o
owwwwwwwwo.o
.owwwwwwoooo
..oooooo....
okkkkkkkkko.
.ooooooooo..
"""
S['melon'] = """
............
............
............
oooooooooooo
onnnnnnnnnno
onnonnnnonno
.onnnnonnno.
.occcccccco.
..ogggggggo.
...oooooo...
............
............
"""
S['blossom'] = """
....oooo....
...oppppo...
.oooppppooo.
opppPppPpppo
oppppyyppppo
oppppyyppppo
opppPppPpppo
.oooppppooo.
...oppppo...
....oooo....
............
............
"""
S['star'] = """
.....oo.....
....oyyo....
....oyyo....
ooooyyyyoooo
oyyyyyyyyyyo
.oyyoyyoyyo.
..ohyyyyho..
..oyyyyyyo..
.oyyyooyyyo.
.oyyo..oyyo.
.oo......oo.
............
"""
S['fire'] = """
.....o......
....oro.....
....orro....
...orrro.o..
..orrrrroro.
.orrrYrrrro.
.orrYYYrrro.
orrYyyyYrrro
orrYyyyyYrro
.orYyyyyYro.
..ooyyyyoo..
....oooo....
"""
S['target'] = """
...oooooo...
.oorrrrrroo.
.orwwwwwwro.
orwwrrrrwwro
orwrrwwrrwro
orwrwrrwrwro
orwrwrrwrwro
orwrrwwrrwro
orwwrrrrwwro
.orwwwwwwro.
.oorrrrrroo.
...oooooo...
"""
S['book'] = """
.ooooooooooo
oGgggggggggo
oGgggggggggo
oGggcccccggo
oGggcooocggo
oGggcccccggo
oGgggggggggo
oGgggggggggo
oGgggggggggo
oGowwwwwwwwo
.ooooooooooo
............
"""
S['books'] = """
............
............
..oooooooooo
..oBbbbbbbbo
..oooooooooo
.oooooooooo.
.oRrrrrrrro.
.oooooooooo.
ooooooooooo.
oGggggggggo.
ooooooooooo.
............
"""
S['bookmark'] = """
..oooooooo..
..oPppppPo..
..oppppppo..
..opphhppo..
..ophpphpo..
..oppppppo..
..oppppppo..
..oppppppo..
..oppppppo..
..oppooppo..
..opo..opo..
..oo....oo..
"""
S['chat'] = """
............
.oooooooooo.
owwwwwwwwwwo
owwwwwwwwwwo
owwGwwGwwGwo
owwwwwwwwwwo
.oooowwooooo
....owo.....
....oo......
............
............
............
"""
S['chart'] = """
............
............
........ooo.
........obo.
....ooo.obo.
....ogo.obo.
ooo.ogo.obo.
opo.ogo.obo.
opo.ogo.obo.
opo.ogo.obo.
oooooooooooo
............
"""
S['medal'] = """
..oo....oo..
..obo..oro..
...obooro...
....oooo....
...oyyyyo...
..oyYyyyyo..
.oyyyYYyyyo.
.oyyyYYyyyo.
..oyyyyyyo..
...oyyyyo...
....oooo....
............
"""
S['trophy'] = """
.oooooooooo.
ooyyyyyyyyoo
oyoyyyyyyoyo
oyoyyYyyyoyo
.ooyyYyyyoo.
...oyyyyo...
....oyyo....
.....oo.....
....oyyo....
...oooooo...
...okkkko...
...oooooo...
"""
S['palette'] = """
............
..oooooooo..
.okkkkkkkko.
okrrkkkbbkko
okrrkkkbbkko
okkkkookkkko
okggkookyyko
okggkkkkyyko
.okkkkkkkko.
..oooooooo..
............
............
"""
S['scroll'] = """
..ooooooooo.
.okkkkkkkkko
..ooooooooo.
..occccccco.
..ocSSSSSco.
..occccccco.
..ocSSSScco.
..occccccco.
..ocSSSSSco.
.okkkkkkkko.
.oooooooooo.
............
"""
S['key'] = """
............
............
.oooo.......
oyyyyo......
oyooyoooooo.
oyooyyyyyyyo
oyyyyooyoyo.
.oooo.oo.o..
............
............
............
............
"""
S['school'] = """
.....o......
.....orr....
.....o......
....oooo....
..oorrrroo..
.orrrrrrrro.
oooooooooooo
ocbccccccbco
occccoocccco
occccoocccco
oooooooooooo
............
"""
S['idcard'] = """
............
............
oooooooooooo
oBBBBBBBBBBo
owkkwwwwwwwo
owkkwSSSSSwo
owkkwwwwwwwo
owwwwSSSwwwo
oooooooooooo
............
............
............
"""
S['clock'] = """
...oooooo...
.oowwwwwwoo.
.owwwwowwwo.
owwwwwowwwwo
owwwwwowwwwo
owwwwwooowwo
owwwwwwwwwwo
owwwwwwwwwwo
.owwwwwwwwo.
.oowwwwwwoo.
...oooooo...
............
"""
S['bulb'] = """
...oooooo...
..oyyyyyyo..
.oyywyyyyyo.
.oywyyyyyyo.
.oyyyyyyyyo.
.oyyyyyyyyo.
..oyyyyyyo..
...oyyyyo...
...oooooo...
...oSSSSo...
...oooooo...
....oSSo....
"""
S['check'] = """
............
..........oo
.........ogo
........ogGo
oo.....ogGo.
ogo...ogGo..
oGgo.ogGo...
.oGgogGo....
..oGgGo.....
...oGo......
....o.......
............
"""
S['cross'] = """
............
.oo......oo.
orro....orro
.orro..orro.
..orroorro..
...orrrro...
...orrrro...
..orroorro..
.orro..orro.
orro....orro
.oo......oo.
............
"""
S['picture'] = """
oooooooooooo
obbbbbbbbbbo
obbbbbbbyybo
obbbbbbbyybo
obbbbobbbbbo
obbbogobbbbo
obbogggobbbo
obogggggobbo
oggggggggggo
oooooooooooo
............
............
"""
S['envelope'] = """
............
............
oooooooooooo
ooccccccccoo
ocooccccooco
occcooooccco
occcccccccco
occcccccccco
oooooooooooo
............
............
............
"""
S['heart'] = """
............
.ooo....ooo.
opppo..opppo
opwppooppppo
oppppppppppo
oppppppppppo
.oppppppppo.
..oppppppo..
...oppppo...
....oppo....
.....oo.....
............
"""
S['question'] = """
...oooooo...
.oobbbbbboo.
.obbwwwwbbo.
obbwwbbwwbbo
obbbbbbwwbbo
obbbbbwwbbbo
obbbbwwbbbbo
obbbbbbbbbbo
.obbbwwbbbo.
.oobbbbbboo.
...oooooo...
............
"""
S['backpack'] = """
....oooo....
...o....o...
.oooooooooo.
obbbbbbbbbbo
obbbbbbbbbbo
obboooooobbo
obbobbbbobbo
obbobyybobbo
obboooooobbo
obbbbbbbbbbo
.oooooooooo.
............
"""
S['apple'] = """
......o.....
......ooGGo.
..ooo.oooo..
.orrrooorro.
orwrrrrrrrro
orwrrrrrrrro
orrrrrrrrrro
orrrrrrrrrro
.orrrrrrrro.
..orrrrrro..
...oooooo...
............
"""
S['fox'] = """
oo........oo
ono......ono
onnoooooonno
onnnnnnnnnno
onnonnnnonno
owwnnnnnnwwo
owwwwoowwwwo
.owwwwwwwwo.
..owwwwwwo..
...oooooo...
............
............
"""
S['cat'] = """
oo........oo
oko......oko
okko....okko
okkooooookko
okkkkkkkkkko
okkokkkkokko
ohkkkookkkho
okkkkkkkkkko
.okkkkkkkko.
..oooooooo..
............
............
"""
S['mushroom'] = """
....oooo....
..oorrrroo..
.orrwwrrrro.
orrrrrrrwwro
orwwrrrrrrro
oooooooooooo
...owwwwo...
...owowwo...
...owwwwo...
....oooo....
............
............
"""
S['tree'] = """
....oooo....
..oogggGoo..
.ogggggggGo.
ogggGgggggGo
oggggggGgggo
oGgggggggGgo
.oGGgggGGGo.
..oooKKoooo.
....oKKo....
....oKKo....
...okKKko...
...oooooo...
"""
S['clover'] = """
....oooo....
...otttto...
..otttTtto..
..otttttto..
.oooottoooo.
ottttootttto
otTttootTtto
ottttootttto
.oooooooooo.
.....oGo....
......oGo...
.......oo...
"""

VARIANTS = {
    'hydrangea': ('blossom', {'p': 'b', 'P': 'B'}),
    'sunflower': ('blossom', {'p': 'y', 'P': 'Y', 'y': 'K'}),
    'book_coral': ('book', {'g': 'r', 'G': 'R'}),
    'book_blue': ('book', {'g': 'b', 'G': 'B'}),
    'leaf_autumn': ('leaf', {'g': 'Y', 'G': 'n'}),
}


def rows(name):
    if name in VARIANTS:
        base, remap = VARIANTS[name]
        return [''.join(remap.get(ch, ch) for ch in r) for r in rows(base)]
    r = [line for line in S[name].strip('\n').split('\n')]
    for i, line in enumerate(r):
        assert len(line) == 12, f'{name} row {i} has {len(line)} cells: {line!r}'
        assert all(ch == '.' or ch in PALETTE for ch in line), f'{name} row {i}: unknown colour in {line!r}'
    assert len(r) == 12, f'{name} has {len(r)} rows'
    return r


def main():
    root = pathlib.Path(__file__).resolve().parent.parent
    names = list(S) + list(VARIANTS)
    out = ['// GENERATED by tools/sprites.py. Edit the sprites there, then run: python tools/sprites.py', '',
           'const kSpriteColors = <String, int>{']
    out += [f"  '{k}': 0xFF{v:06X}," for k, v in PALETTE.items()]
    out += ['};', '', 'const kSprites = <String, List<String>>{']
    for n in names:
        out.append(f"  '{n}': [")
        out += [f"    '{r}'," for r in rows(n)]
        out.append('  ],')
    out.append('};')
    (root / 'lib/ui/sprites.g.dart').write_text('\n'.join(out) + '\n', encoding='utf-8')

    try:
        from PIL import Image, ImageDraw
    except ImportError:
        return print('wrote sprites.g.dart (install Pillow for the preview)')
    scale, cols = 8, 8
    cell = 12 * scale + 24
    img = Image.new('RGB', (cols * cell, ((len(names) + cols - 1) // cols) * (cell + 14)), (251, 248, 239))
    d = ImageDraw.Draw(img)
    for i, n in enumerate(names):
        x0, y0 = (i % cols) * cell + 12, (i // cols) * (cell + 14) + 8
        for y, r in enumerate(rows(n)):
            for x, ch in enumerate(r):
                if ch != '.':
                    v = PALETTE[ch]
                    d.rectangle([x0 + x * scale, y0 + y * scale, x0 + (x + 1) * scale - 1, y0 + (y + 1) * scale - 1],
                                fill=(v >> 16, (v >> 8) & 255, v & 255))
        d.text((x0, y0 + 12 * scale + 4), n, fill=(46, 59, 53))
    (root / 'docs').mkdir(exist_ok=True)
    img.save(root / 'docs/sprites_preview.png')
    print(f'wrote {len(names)} sprites + docs/sprites_preview.png')


if __name__ == '__main__':
    main()
