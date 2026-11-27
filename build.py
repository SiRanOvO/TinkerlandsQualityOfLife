"""Package Map Auto Explore with strict JSON records and native language objects."""
import json
import re
from pathlib import Path
import zipfile

ROOT = Path(__file__).resolve().parent
VERSION = '1.1.2'
PACKAGE_NAME = f'Map_Auto_Explore_{VERSION}.zip'
SCRIPT_NAME = 'scripts/MapAutoExplore@MapAutoExplore.json'
LANGUAGES = ('english', 'spanish', 'french', 'german', 'portuguese', 'japanese',
             'korean', 'chinese_traditional', 'chinese_simplified', 'russian')


def build(destination=None):
    if not re.fullmatch(r'(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)', VERSION):
        raise ValueError('VERSION must use three numeric components: x.x.x')
    destination = Path(destination) if destination else ROOT / PACKAGE_NAME
    source = (ROOT / 'src' / 'map_auto_explore.gml').read_text(encoding='utf-8').replace('@VERSION@', VERSION)
    record = {'id': 5001, 'key': 'MapAutoExplore@MapAutoExplore',
              'event': 'E_CS_EVENT.None',
              'code': source.replace(',', '#$#').replace('"', '%$%')}
    script = json.dumps(record, ensure_ascii=False, indent=2).encode('utf-8')
    destination.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(destination, 'w', zipfile.ZIP_DEFLATED) as archive:
        archive.comment = f'Map Auto Explore {VERSION}'.encode('ascii')
        archive.writestr(SCRIPT_NAME, script)
        # mod_load/import_language use these extensionless root JSON objects.
        for language in LANGUAGES:
            archive.writestr(language, '{}')
    with zipfile.ZipFile(destination) as archive:
        assert archive.read(SCRIPT_NAME) == script
        assert archive.namelist() == [SCRIPT_NAME, *LANGUAGES]
        assert archive.comment == f'Map Auto Explore {VERSION}'.encode('ascii')
        restored = json.loads(archive.read(SCRIPT_NAME))['code']
        assert restored.replace('#$#', ',').replace('%$%', '"') == source
        for language in LANGUAGES:
            assert json.loads(archive.read(language)) == {}
    return destination


if __name__ == '__main__':
    print(build())
