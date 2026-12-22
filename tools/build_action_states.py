"""Rebuild Sunder's tintable action textures from original silhouettes."""
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1] / 'addon/Sunder/Media/Icons'
HEADERS = (
    'close', 'search', 'window-menu', 'collapse-up', 'collapse-down', 'dock',
    'lock', 'lock-filled', 'unlock', 'roster', 'info', 'archive', 'maximize',
    'restore-size', 'minimize', 'chat-title',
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
        # A return arrow entering an open window.
        bevel(2, 2, 14, 16, 1)
        bevel(4, 4, 12, 14, .25, 0)
        bevel(10, 5.5, 15, 12.5, 0, 0)
        polygon((5, 9), (9, 5.25), (9, 8), (16.5, 8),
                (16.5, 10), (9, 10), (9, 12.75))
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


if __name__ == '__main__':
    for name in ('favorite', 'pin'):
        image = Image.open(ROOT / f'{name}.tga').convert('RGBA')
        mask = image.getchannel('A').point(lambda value: 255 if value > 64 else 0)
        ImageDraw.floodfill(mask, (0, 0), 128)
        fill = mask.point(lambda value: 255 if value == 0 else 0)
        image.paste('white', (0, 0, image.width, image.height), fill)
        image.save(ROOT / f'{name}-filled.tga')
    for name in HEADERS:
        header_icon(name).save(ROOT / f'{name}.tga')
    print('Rebuilt selected action textures and semantic window icons.')
