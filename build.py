"""Build one installable ZIP using the game's verified script database format."""
import argparse
import json
import re
from pathlib import Path
import zipfile

ROOT = Path(__file__).resolve().parent
VERSION = '1.0.1'
PACKAGE_NAME = f'TargetReforge_{VERSION}.zip'
LANGUAGES = ('english', 'spanish', 'french', 'german', 'portuguese', 'japanese',
             'korean', 'chinese_traditional', 'chinese_simplified', 'russian')


def build(source: str, destination: Path, key: str = 'TargetReforge@main') -> None:
    if not re.fullmatch(r'(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)', VERSION):
        raise ValueError('VERSION must use three numeric components: x.x.x')
    # ModTool's exporter escapes commas/quotes before the game decodes code.
    record = {
        # IDs already present in __DB_SCRIPT replace that row. Use an export ID
        # outside native/local row indices so the loader appends this mod by key.
        'id': 65000,
        'key': key,
        'event': 'E_CS_EVENT.None',
        'code': source.replace(',', '#$#').replace('"', '%$%'),
    }
    destination.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(destination, 'w', zipfile.ZIP_DEFLATED) as archive:
        archive.comment = f'Target Reforge {VERSION}'.encode('ascii')
        archive.writestr('scripts/' + key + '.json', json.dumps(record, ensure_ascii=False, indent='\t'))
        # The native loader expects a root JSON object named for every language,
        # even for script-only mods; import_language enumerates them on switching.
        for language in LANGUAGES:
            archive.writestr(language, '{}')
    with zipfile.ZipFile(destination) as archive:
        payload = json.loads(archive.read(archive.namelist()[0]))
        restored = payload['code'].replace('#$#', ',').replace('%$%', '"')
        assert restored == source
        assert archive.comment == f'Target Reforge {VERSION}'.encode('ascii')
        for language in LANGUAGES:
            assert json.loads(archive.read(language)) == {}


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--test', type=Path, help='Append an in-engine test script.')
    parser.add_argument('--out', type=Path, default=ROOT / PACKAGE_NAME)
    args = parser.parse_args()
    source = (ROOT / 'src' / 'target_reforge.gml').read_text(encoding='utf-8')
    if args.test:
        source += '\n' + args.test.read_text(encoding='utf-8')
    build(source, args.out)
    print(args.out)
