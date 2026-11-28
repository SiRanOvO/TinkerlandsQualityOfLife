"""Build a script-only Night Vision mod using the native mod loader format."""
import json
import re
from pathlib import Path
import zipfile

ROOT = Path(__file__).resolve().parent
VERSION = '1.1.0'
PACKAGE_NAME = f'NightVision_{VERSION}.zip'
LANGUAGES = ('english', 'spanish', 'french', 'german', 'portuguese', 'japanese',
             'korean', 'chinese_traditional', 'chinese_simplified', 'russian')


def build(destination=None, *, source=None):
    if not re.fullmatch(r'(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)', VERSION):
        raise ValueError('VERSION must use three numeric components: x.x.x')
    destination = Path(destination) if destination else ROOT / PACKAGE_NAME
    if source is None:
        source = (ROOT / 'src' / 'night_vision.gml').read_text(encoding='utf-8')
    key = 'NightVision@main'
    record = {'id': 64000, 'key': key, 'event': 'E_CS_EVENT.None',
              'code': source.replace(',', '#$#').replace('"', '%$%')}
    destination.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(destination, 'w', zipfile.ZIP_DEFLATED) as z:
        z.comment = f'Night Vision {VERSION}'.encode('ascii')
        z.writestr(f'scripts/{key}.json', json.dumps(record, ensure_ascii=False))
        # The native import_language enumerates every installed mod's language
        # object. Include all languages even though labels are selected in GML.
        for language in LANGUAGES:
            z.writestr(language, '{}')
    with zipfile.ZipFile(destination) as z:
        restored = json.loads(z.read(f'scripts/{key}.json'))['code']
        assert restored.replace('#$#', ',').replace('%$%', '"') == source
        assert len(z.namelist()) == 11
        assert z.comment == f'Night Vision {VERSION}'.encode('ascii')
        for language in LANGUAGES:
            assert json.loads(z.read(language)) == {}
    return destination


if __name__ == '__main__':
    print(build())
