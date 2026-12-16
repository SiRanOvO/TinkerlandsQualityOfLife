"""SiRanLib 1.0.0 | Tinkerlands ZIP helpers. Vendored by sync.py, standard library only."""
import json
import re

LANGUAGES = ('english', 'spanish', 'french', 'german', 'portuguese', 'japanese',
             'korean', 'chinese_traditional', 'chinese_simplified', 'russian')


def check_version(version):
    if not re.fullmatch(r'(0|[1-9][0-9]*)([.](0|[1-9][0-9]*)){2}', version):
        raise ValueError(f'Expected x.x.x, got {version!r}')


def script_record(key, ident, source):
    return {'id': ident, 'key': key, 'event': 'E_CS_EVENT.None',
            'code': source.replace(',', '#$#').replace('"', '%$%')}


def verify_package(archive, scripts):
    """Check native script round trips and the ten root objects the loader reads."""
    names = archive.namelist()
    if len(names) != len(set(names)):
        raise ValueError('Duplicate ZIP member')
    for language in LANGUAGES:
        if not isinstance(json.loads(archive.read(language)), dict):
            raise ValueError(f'Expected JSON object in {language}')
    for name, source in scripts.items():
        encoded = json.loads(archive.read(name))['code']
        if encoded.replace('#$#', ',').replace('%$%', '"') != source:
            raise ValueError(f'Native script encoding changed {name}')
