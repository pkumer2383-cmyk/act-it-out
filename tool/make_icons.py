"""Draws the Act It Out app icon and launch image with Pillow.

The icon is the game itself: a striped red curtain, a spotlight, and a white
cue card with three numbered stage directions, the first one lit yellow.
Run from the repo root:  python3 tool/make_icons.py
"""
import json
import os

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.join('ios', 'Runner', 'Assets.xcassets')
FONT = os.path.join('assets', 'fonts', 'Fredoka-Bold.ttf')

CURTAIN = (176, 18, 44)
CURTAIN2 = (140, 12, 34)
SPOT = (255, 210, 63)
INK = (29, 11, 16)
LINE = (240, 217, 221)
WHITE = (255, 255, 255)

S = 1024


def icon():
    im = Image.new('RGB', (S, S), CURTAIN)
    d = ImageDraw.Draw(im)
    # Curtain folds, scaled up from the 80 px repeat of the web page.
    for x in range(44, S, 128):
        d.rectangle([x, 0, x + 26, S], fill=CURTAIN2)
    # Spotlight: a soft yellow glow behind the card.
    glow = Image.new('L', (S, S), 0)
    ImageDraw.Draw(glow).ellipse([150, 170, 874, 894], fill=150)
    glow = glow.filter(ImageFilter.GaussianBlur(90))
    im = Image.composite(Image.new('RGB', (S, S), SPOT), im, glow)
    # The cue card, tilted a little, with a yellow ring and a drop shadow.
    card = Image.new('RGBA', (600, 640), (0, 0, 0, 0))
    c = ImageDraw.Draw(card)
    c.rounded_rectangle([0, 0, 599, 639], radius=64, fill=SPOT)
    c.rounded_rectangle([22, 22, 577, 617], radius=48, fill=WHITE)
    font = ImageFont.truetype(FONT, 64)
    for i, y in enumerate([110, 290, 470]):
        on = i == 0
        c.ellipse([70, y, 170, y + 100], fill=SPOT if on else LINE)
        num = str(i + 1)
        w = c.textlength(num, font=font)
        c.text((120 - w / 2, y + 10), num, font=font, fill=INK if on else (107, 74, 82))
        c.rounded_rectangle(
            [210, y + 30, 520 if on else 470, y + 70], radius=20,
            fill=INK if on else LINE)
    card = card.rotate(-6, resample=Image.BICUBIC, expand=True)
    pad = Image.new('RGBA', (card.width + 160, card.height + 160), (0, 0, 0, 0))
    pad.paste(card, (80, 80), card)
    card = pad
    shadow = Image.new('RGBA', card.size, (0, 0, 0, 0))
    shadow.putalpha(card.getchannel('A').point(lambda a: 90 if a else 0))
    shadow = shadow.filter(ImageFilter.GaussianBlur(18))
    x = (S - card.width) // 2
    y = (S - card.height) // 2 + 10
    im.paste((0, 0, 0), (x, y + 34), shadow)
    im.paste(card, (x, y), card)
    return im


def main():
    base = icon()
    icon_dir = os.path.join(ROOT, 'AppIcon.appiconset')
    spec = json.load(open(os.path.join(icon_dir, 'Contents.json')))
    for img in spec['images']:
        size = float(img['size'].split('x')[0])
        scale = int(img['scale'][0])
        px = round(size * scale)
        base.resize((px, px), Image.LANCZOS).save(
            os.path.join(icon_dir, img['filename']))
    os.makedirs('store', exist_ok=True)
    base.save(os.path.join('store', 'icon-1024.png'))
    # Launch image: the card alone on the curtain colour (the storyboard's
    # background is set to the same red).
    launch_dir = os.path.join(ROOT, 'LaunchImage.imageset')
    small = base.resize((256, 256), Image.LANCZOS)
    for scale, name in [(1, 'LaunchImage.png'), (2, 'LaunchImage@2x.png'),
                        (3, 'LaunchImage@3x.png')]:
        small.resize((96 * scale, 96 * scale), Image.LANCZOS).save(
            os.path.join(launch_dir, name))
    print('icons and launch image written')


if __name__ == '__main__':
    main()
