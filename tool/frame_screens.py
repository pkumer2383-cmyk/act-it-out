"""Adds a caption above each raw screenshot for the App Store.

Input: tool/screens/raw/*.png from the screenshot test (1290 x 2796).
Output: store/screenshots/*.png, also 1290 x 2796, the 6.7-inch size that
App Store Connect accepts for iPhone (it scales them for smaller phones).
"""
import os

from PIL import Image, ImageDraw, ImageFilter, ImageFont

W, H = 1290, 2796
CURTAIN = (176, 18, 44)
CURTAIN2 = (140, 12, 34)
SPOT = (255, 210, 63)
FONT = os.path.join('assets', 'fonts', 'Fredoka-Bold.ttf')
TEXT = os.path.join('assets', 'fonts', 'NunitoSans-SemiBold.ttf')

CAPTIONS = [
    ('1-card', 'Read one clue at a time', 'Fewer clues, more points'),
    ('2-setup', 'Two players, one phone', 'Five decks, 160 cards'),
    ('3-lightning', 'Lightning round', 'As many words as you can'),
    ('4-hand-off', 'Pass the phone, swap roles', 'No peeking at the card'),
    ('5-winner', 'Every card, every point', 'Then play again'),
]


def background():
    im = Image.new('RGB', (W, H), CURTAIN)
    d = ImageDraw.Draw(im)
    for x in range(56, W, 160):
        d.rectangle([x, 0, x + 24, H], fill=CURTAIN2)
    return im


def frame(name, title, sub):
    raw = Image.open(os.path.join('tool', 'screens', 'raw', f'{name}.png'))
    raw = raw.convert('RGB')
    im = background()
    d = ImageDraw.Draw(im)
    big = ImageFont.truetype(FONT, 104)
    small = ImageFont.truetype(TEXT, 58)
    y = 190
    for text, font, fill in [(title, big, (255, 255, 255)), (sub, small, SPOT)]:
        w = d.textlength(text, font=font)
        d.text(((W - w) / 2, y), text, font=font, fill=fill)
        y += 150 if font is big else 0
    # The phone screen, scaled and rounded, its empty bottom running off.
    scale = 0.84
    shot = raw.resize((round(W * scale), round(H * scale)), Image.LANCZOS)
    mask = Image.new('L', shot.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        [0, 0, shot.width - 1, shot.height - 1], radius=96, fill=255)
    x = (W - shot.width) // 2
    top = 560
    ring = Image.new('L', (shot.width + 40, shot.height + 40), 0)
    ImageDraw.Draw(ring).rounded_rectangle(
        [0, 0, ring.width - 1, ring.height - 1], radius=116, fill=255)
    shadow = ring.filter(ImageFilter.GaussianBlur(30))
    im.paste((60, 0, 10), (x - 20, top - 4), shadow)
    im.paste((24, 8, 12), (x - 20, top - 20), ring)
    im.paste(shot, (x, top), mask)
    out = os.path.join('store', 'screenshots')
    os.makedirs(out, exist_ok=True)
    im.save(os.path.join(out, f'{name}.png'))


if __name__ == '__main__':
    for caption in CAPTIONS:
        frame(*caption)
    print('framed', len(CAPTIONS), 'screenshots')
