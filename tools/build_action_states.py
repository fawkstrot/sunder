"""Rebuild Sunder's tintable action textures from original silhouettes."""
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1] / 'addon/Sunder/Media/Icons'
HEADERS = (
    'close', 'search', 'window-menu', 'collapse-up', 'collapse-down', 'dock',
    'lock', 'lock-filled', 'unlock', 'roster', 'info', 'archive', 'maximize',
    'restore-size', 'minimize', 'chat-title',
)
SMALL_ICONS = (
    'detach', 'guild', 'party', 'raid', 'whispers', 'combat-log', 'unread',
    'left', 'right', 'reply', 'settings', 'inbox', 'pin', 'pin-filled',
    'favorite', 'favorite-filled', 'guild-book', 'trade', 'windows', 'read',
)


def header_icon(name):
    """Draw in 18-unit display coordinates, supersample, then export at 32px."""
    scale = 16
    mask = Image.new('L', (18 * scale,) * 2)
    draw = ImageDraw.Draw(mask)

    def polygon(*points, ink=255):
        draw.polygon([(round(x * scale), round(y * scale)) for x, y in points], fill=ink)

    def bevel(x, y, right, bottom, cut=.6, ink=255):
        polygon((x + cut, y), (right - cut, y), (right, y + cut),
                (right, bottom - cut), (right - cut, bottom), (x + cut, bottom),
                (x, bottom - cut), (x, y + cut), ink=ink)

    def circle(x, y, radius, ink=255):
        draw.ellipse(tuple(round(v * scale) for v in
                           (x - radius, y - radius, x + radius, y + radius)), fill=ink)

    if name == 'chat-title':
        # Cut a clear gutter into the rear bubble before adding the front one.
        # The gap stays at least a pixel wide at the 12-unit header size.
        draw.rounded_rectangle((5.75 * scale, 5 * scale, 17 * scale, 14.5 * scale),
                               radius=2.75 * scale, fill=255)
        polygon((10, 13.5), (15, 12), (16, 17.25))
        draw.rounded_rectangle((0, 0, 15.25 * scale, 12.25 * scale),
                               radius=4.25 * scale, fill=0)
        draw.rounded_rectangle((scale, 1.5 * scale, 13.5 * scale, 10.5 * scale),
                               radius=2.5 * scale, fill=255)
        polygon((3.5, 9), (8.25, 9.75), (2.5, 13.5))
    elif name == 'search':
        circle(7.5, 7.5, 5.75)
        circle(7.5, 7.5, 3.8, 0)
        polygon((10, 11.75), (11.75, 10), (16.4, 14.65), (14.65, 16.4))
    elif name == 'window-menu':
        for y in (3, 8, 13):
            bevel(2, y, 16, y + 2)
    elif name in ('collapse-up', 'collapse-down'):
        polygon((1.75, 11.5), (9, 4.75), (16.25, 11.5),
                (14.75, 13), (9, 7.75), (3.25, 13))
        if name == 'collapse-down':
            mask = mask.transpose(Image.Transpose.FLIP_TOP_BOTTOM)
    elif name == 'close':
        for x, other in ((2, 16), (16, 2)):
            offset = 1.5 if x == 2 else -1.5
            polygon((x, 3.5), (x + offset, 2), (other, 14.5), (other - offset, 16))
    elif name == 'dock':
        # Stop the bracket short of the arrowhead so both shoulders stay visible.
        polygon((2, 1.75), (8, 1.75), (8, 4.3), (4, 4.3),
                (4, 13.7), (8, 13.7), (8, 16.25), (2, 16.25),
                (1.25, 15.5), (1.25, 2.5))
        polygon((5.55, 9), (12, 3), (12, 7.5), (16.75, 7.5),
                (16.75, 10.5), (12, 10.5), (12, 15))
    elif name in ('lock', 'lock-filled', 'unlock'):
        circle(9, 6, 4.5)
        circle(9, 6, 2.5, 0)
        bevel(4, 6, 14, 11, 0, 0)
        bevel(4.5, 6, 6.5, 9, 0)
        if name != 'unlock':
            bevel(11.5, 6, 13.5, 9, 0)
        else:
            bevel(11, 5, 14, 7, 0, 0)
        bevel(3, 7.5, 15, 16.5, 1.25)
        if name != 'lock-filled':
            bevel(5, 9.5, 13, 14.5, .4, 0)
    elif name == 'roster':
        circle(5.5, 5.75, 3)
        polygon((1.25, 15), (1.25, 12), (3.25, 10.25), (7.75, 10.25),
                (9.75, 12), (9.75, 15))
        for y in (4, 8.5, 13):
            bevel(11.25, y, 16.75, y + 2, .4)
    elif name == 'info':
        circle(9, 9, 7.5)
        circle(9, 9, 5.75, 0)
        circle(9, 5.85, 1.15)
        bevel(8, 8.25, 10, 13, .25)
    elif name == 'archive':
        bevel(2.5, 3, 15.5, 15.5, 1)
        bevel(4.25, 7, 13.75, 13.75, .25, 0)
        bevel(1.5, 2.5, 16.5, 7)
        bevel(3.25, 4.25, 14.75, 5.25, .25, 0)
        bevel(7, 8.5, 11, 10.25, .4)
    elif name == 'maximize':
        bevel(2, 2, 16, 16, 1)
        bevel(4, 4, 14, 14, .25, 0)
    elif name == 'restore-size':
        bevel(6, 2, 16, 12, 1)
        bevel(5, 4, 14, 13, 0, 0)
        bevel(2, 6, 12, 16, 1)
        bevel(4, 8, 10, 14, .25, 0)
    elif name == 'minimize':
        bevel(2, 11, 16, 13.25)
    else:
        raise ValueError(name)

    image = Image.new('RGBA', (32, 32), 'white')
    image.putalpha(mask.resize(image.size, Image.Resampling.LANCZOS))
    return image


def small_icon(name):
    """Draw at the native 12-unit design size, with explicit negative space."""
    scale = 24
    mask = Image.new('L', (12 * scale,) * 2)
    draw = ImageDraw.Draw(mask)

    def polygon(*points, ink=255):
        draw.polygon([(round(x * scale), round(y * scale)) for x, y in points], fill=ink)

    def box(x, y, right, bottom, radius=0, ink=255):
        bounds = tuple(round(v * scale) for v in (x, y, right, bottom))
        draw.rounded_rectangle(bounds, radius=round(scale * radius), fill=ink)

    if name == 'detach':
        polygon((1, 3), (4.7, 3), (4.7, 4.9), (2.4, 4.9), (2.4, 9.6),
                (7.1, 9.6), (7.1, 7.3), (9, 7.3), (9, 11), (8.4, 11.6),
                (1, 11.6), (.4, 11), (.4, 3.6))
        polygon((5.8, .4), (11, .4), (11.6, 1), (11.6, 6.2), (9.6, 6.2),
                (9.6, 3.85), (5.35, 8.1), (3.9, 6.65), (8.15, 2.4), (5.8, 2.4))
    elif name == 'windows':
        # Wide panes with title bars, distinct from the square restore-size action.
        box(3.35, .8, 11.65, 8, .85)
        box(3, 2.85, 10, 9, ink=0)
        box(.35, 4.1, 8.35, 11.2, .85)
        box(2, 6.4, 6.7, 9.55, ink=0)
    elif name == 'read':
        # Leave daylight between the parallel strokes of the double check.
        polygon((.1, 6.2), (1.45, 4.85), (3.55, 6.95), (7.4, 2.15),
                (8.8, 3.3), (3.7, 9.8))
        polygon((5.8, 9), (10.6, 3), (12, 4.15), (7.2, 10.15))
    elif name == 'guild':
        polygon((.6, .7), (3.05, .7), (3.05, 2.9), (4.8, 2.9), (4.8, .7),
                (7.2, .7), (7.2, 2.9), (8.95, 2.9), (8.95, .7), (11.4, .7),
                (11.4, 4.05), (10.24, 5.25), (10.24, 9.6), (11.3, 10.25),
                (11.3, 11.4), (.7, 11.4), (.7, 10.25), (1.76, 9.6),
                (1.76, 5.25), (.6, 4.05))
        box(4.56, 6.5, 7.44, 13, 1.44, 0)
    elif name == 'trade':
        # An open market stall. Keep daylight between the awning and counter.
        box(1.5, 5, 3.1, 10.5)
        box(8.9, 5, 10.5, 10.5)
        box(.9, 9.15, 11.1, 11.3, .35)
        polygon((1.85, .75), (10.15, .75), (11.75, 4.7), (11.75, 5.25),
                (11.1, 5.95), (9.5, 5.95), (8.8, 5.26), (8.05, 5.95),
                (6.75, 5.95), (6, 5.26), (5.25, 5.95), (3.95, 5.95),
                (3.2, 5.26), (2.5, 5.95), (.9, 5.95), (.25, 5.25), (.25, 4.7))
        for x in (3, 8):
            dx = .75 if x == 3 else -.75
            polygon((x, 4.6), (x + 1, 4.6), (x + 1 + dx, 1.95), (x + dx, 1.95), ink=0)
    elif name == 'guild-book':
        # Bow the page edges toward the spine and leave the fold uninked.
        page = ((.45, 1.55), (1.9, 1.25), (3.25, 1.42), (4.35, 1.9),
                (5.13, 2.6), (5.13, 10.8), (4.05, 10.12), (2.65, 9.65),
                (.65, 9.65), (.3, 9.3), (.3, 1.85))
        polygon(*page)
        polygon(*((12 - x, y) for x, y in page))
    elif name == 'party':
        box(1.9, 1.15, 6.2, 5.45, 2.15)
        box(7.4, 2.17, 10.96, 5.73, 1.78)
        polygon((.25, 10.85), (.25, 9.45), (.6, 8.15), (1.5, 7.2), (2.7, 6.78),
                (4.05, 6.65), (5.4, 6.78), (6.6, 7.2), (7.5, 8.15),
                (7.85, 9.45), (7.85, 10.85))
        polygon((7.72, 6.9), (9.8, 7), (11.3, 7.8), (11.8, 9.5),
                (11.8, 10.45), (9.1, 10.45), (9.1, 9.4), (8.7, 8))
    elif name == 'raid':
        polygon((.28, .25), (3.28, .97), (8.96, 7.48), (10.36, 6.12),
                (11.33, 7.1), (10.05, 8.48), (11.8, 10.25), (10.25, 11.8),
                (8.48, 10.05), (7.1, 11.33), (6.12, 10.36), (7.48, 8.96), (.97, 3.28))
        polygon((11.72, .25), (11.03, 3.28), (8.05, 5.91), (6.69, 4.37), (8.72, .97))
        polygon((4.32, 6.6), (5.8, 7.9), (4.52, 8.96), (5.88, 10.36),
                (4.9, 11.33), (3.52, 10.05), (1.75, 11.8), (.2, 10.25),
                (1.95, 8.48), (.67, 7.1), (1.64, 6.12), (3.04, 7.48))
    elif name in ('whispers', 'inbox'):
        box(.6, .96, 11.4, 9.05, 1.65 if name == 'whispers' else .8)
        polygon((2.9, 8), (7.2, 8), (2.15, 11.6))
        if name == 'whispers':
            box(3.2, 4, 5.1, 6, ink=0)
            box(6.9, 4, 8.8, 6, ink=0)
        else:
            box(2.55, 3.2, 9.45, 4.55, ink=0)
            box(2.55, 5.7, 7.08, 7, ink=0)
    elif name == 'combat-log':
        polygon((1.5, 1.35), (2.3, .55), (7.3, .55), (10.65, 3.9),
                (10.65, 10.65), (9.85, 11.45), (2.3, 11.45), (1.5, 10.65))
        box(3.2, 4.25, 8.9, 5.7, ink=0)
        box(3.2, 7.15, 7.45, 8.6, ink=0)
    elif name == 'unread':
        box(2.3, 2.3, 9.7, 9.7, 3.7)
    elif name in ('left', 'right'):
        polygon((8.15, .93), (9.57, 2.35), (5.92, 6), (9.57, 9.65),
                (8.15, 11.07), (3.08, 6))
        if name == 'right':
            mask = mask.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    elif name == 'reply':
        polygon((.38, 5.35), (5.43, .83), (5.43, 3.72), (7.55, 4),
                (9.15, 4.8), (10.4, 6.2), (11.3, 8.3), (11.64, 10.61),
                (10.1, 8.75), (8.55, 7.6), (7, 7.1), (5.43, 6.92), (5.43, 9.85))
    elif name == 'settings':
        polygon((4.94, .13), (7.06, .13), (7.38, 1.59), (8.14, 1.91),
                (9.42, 1.12), (10.88, 2.58), (10.09, 3.86), (10.41, 4.62),
                (11.87, 4.94), (11.87, 7.06), (10.41, 7.38), (10.09, 8.14),
                (10.88, 9.42), (9.42, 10.88), (8.14, 10.09), (7.38, 10.41),
                (7.06, 11.87), (4.94, 11.87), (4.62, 10.41), (3.86, 10.09),
                (2.58, 10.88), (1.12, 9.42), (1.91, 8.14), (1.59, 7.38),
                (.13, 7.06), (.13, 4.94), (1.59, 4.62), (1.91, 3.86),
                (1.12, 2.58), (2.58, 1.12), (3.86, 1.91), (4.62, 1.59))
        box(3.88, 3.88, 8.12, 8.12, 2.12, 0)
    elif name in ('pin', 'pin-filled'):
        polygon((2.4, .8), (9.6, .8), (9.6, 2.32), (8.85, 2.32), (8.85, 5.62),
                (10.48, 7.82), (10.48, 8.56), (6.73, 8.56), (6.38, 11.46),
                (6, 12), (5.62, 11.46), (5.27, 8.56), (1.52, 8.56),
                (1.52, 7.82), (3.15, 5.62), (3.15, 2.32), (2.4, 2.32))
        if name == 'pin':
            polygon((4.7, 2.32), (7.3, 2.32), (7.3, 6.04), (8.02, 7.06),
                    (3.98, 7.06), (4.7, 6.04), ink=0)
    elif name in ('favorite', 'favorite-filled'):
        polygon((6, .32), (7.82, 3.84), (11.74, 4.42), (8.9, 7.24), (9.55, 11.16),
                (6, 9.34), (2.45, 11.16), (3.1, 7.24), (.26, 4.42), (4.18, 3.84))
        if name == 'favorite':
            polygon((6, 3.52), (6.87, 5.18), (8.75, 5.48), (7.39, 6.81), (7.69, 8.69),
                    (6, 7.78), (4.31, 8.69), (4.61, 6.81), (3.25, 5.48), (5.13, 5.18), ink=0)
    else:
        raise ValueError(name)
    image = Image.new('RGBA', (32, 32), 'white')
    image.putalpha(mask.resize(image.size, Image.Resampling.LANCZOS))
    return image


if __name__ == '__main__':
    for name in SMALL_ICONS:
        small_icon(name).save(ROOT / f'{name}.tga')
    for name in HEADERS:
        header_icon(name).save(ROOT / f'{name}.tga')
    print('Rebuilt selected action textures and semantic window icons.')
