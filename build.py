"""Build the Fisherman Table package for Tinkerlands' native mod loader."""
import json
import re
from pathlib import Path
import zipfile

ROOT = Path(__file__).resolve().parent
VERSION = '1.0.0'
PACKAGE_NAME = f'FishermanTable_{VERSION}.zip'
SCRIPT_KEY = 'FishermanTable@main'
SCRIPT_ID = 64002
LANGUAGES = ('english', 'spanish', 'french', 'german', 'portuguese', 'japanese',
             'korean', 'chinese_traditional', 'chinese_simplified', 'russian')


def build(destination=None, *, source=None):
    if not re.fullmatch(r'(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)', VERSION):
        raise ValueError('VERSION must use three numeric components: x.x.x')
    destination = Path(destination) if destination else ROOT / PACKAGE_NAME
    if source is None:
        source = (ROOT / 'src' / 'fisherman_table.gml').read_text(encoding='utf-8')
        if not source.startswith(f'// Fisherman Table {VERSION}'):
            raise ValueError('Source version does not match VERSION')
    record = {'id': SCRIPT_ID, 'key': SCRIPT_KEY, 'event': 'E_CS_EVENT.None',
              'code': source.replace(',', '#$#').replace('"', '%$%')}
    destination.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(destination, 'w', zipfile.ZIP_DEFLATED) as package:
        package.comment = f'Fisherman Table {VERSION}'.encode('ascii')
        package.writestr(f'scripts/{SCRIPT_KEY}.json', json.dumps(record, ensure_ascii=False))
        for language in LANGUAGES:
            package.writestr(language, '{}')
    with zipfile.ZipFile(destination) as package:
        restored = json.loads(package.read(f'scripts/{SCRIPT_KEY}.json'))
        assert restored['code'].replace('#$#', ',').replace('%$%', '"') == source
        assert restored['id'] == SCRIPT_ID and restored['key'] == SCRIPT_KEY
        assert len(package.namelist()) == 11
        assert package.comment == f'Fisherman Table {VERSION}'.encode('ascii')
        for language in LANGUAGES:
            assert isinstance(json.loads(package.read(language)), dict)
    return destination


if __name__ == '__main__':
    print(build())
