"""Build website icons offline from the package logo (requires Pillow)."""
from pathlib import Path
import json
from PIL import Image

source = Image.open('man/figures/logo.png').convert('RGBA')
size = max(source.size)
square = Image.new('RGBA', (size, size))
square.alpha_composite(source, ((size - source.width) // 2,
                              (size - source.height) // 2))
target = Path('pkgdown/favicon')
target.mkdir(parents=True, exist_ok=True)
for name, width in [('favicon-16x16.png', 16), ('favicon-32x32.png', 32),
                    ('apple-touch-icon.png', 180), ('android-chrome-192x192.png', 192),
                    ('android-chrome-512x512.png', 512)]:
    square.resize((width, width), Image.Resampling.LANCZOS).save(target / name)
square.save(target / 'favicon.ico', sizes=[(16, 16), (32, 32), (48, 48)])
manifest = {
    'name': 'nonResponder', 'short_name': 'nonResponder',
    'icons': [{'src': f'android-chrome-{n}x{n}.png', 'sizes': f'{n}x{n}',
               'type': 'image/png'} for n in (192, 512)],
    'theme_color': '#1f4a3d', 'background_color': '#ffffff', 'display': 'standalone'
}
(target / 'site.webmanifest').write_text(json.dumps(manifest, indent=2) + '\n', encoding='utf-8')
