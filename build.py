"""Package QoL and, on request, the independent settings API example."""
import argparse
import base64
import hashlib
import json
from pathlib import Path
import re
from zipfile import ZIP_DEFLATED, ZipFile

ROOT = Path(__file__).resolve().parent
VERSION = '1.6.0'
LANGUAGES = ('english', 'spanish', 'french', 'german', 'portuguese', 'japanese',
             'korean', 'chinese_traditional', 'chinese_simplified', 'russian')


def write_package(path, key, script_id, source, comment, item=None):
    with ZipFile(path, 'w', ZIP_DEFLATED) as package:
        for language in LANGUAGES:
            package.writestr(language, '{}')
        package.writestr(f'scripts/{key}.json', json.dumps({
            'key': key, 'id': script_id, 'event': 'E_CS_EVENT.None',
            'code': source.replace(',', '#$#').replace('"', '%$%'),
        }))
        package.comment = comment.encode('ascii')
        if item is not None:
            package.writestr(f'items/{item["key"]}.json', json.dumps(item))
    with ZipFile(path) as package:
        assert package.testzip() is None
        assert all(isinstance(json.loads(package.read(name)), dict) for name in LANGUAGES)
        assert json.loads(package.read(f'scripts/{key}.json'))['code'].replace('#$#', ',').replace('%$%', '"') == source
        if item is not None:
            assert json.loads(package.read(f'items/{item["key"]}.json')) == item
    return path


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--example', action='store_true')
    parser.add_argument('--candidate', action='store_true', help='Build a candidate under verification/')
    parser.add_argument('--native-library', type=Path, help='Embed the compiled Windows x64 GPS route planner')
    parser.add_argument('--discovery-library', type=Path, help='Embed the compiled Windows x64 discovery and fuel bridge')
    args = parser.parse_args()
    if not re.fullmatch(r'\d+\.\d+\.\d+', VERSION):
        raise ValueError('VERSION must be x.x.x')
    output = ROOT / 'verification' if args.candidate else ROOT
    output.mkdir(exist_ok=True)
    modules = ('target_reforge', 'target_reforge_ui', 'fisherman_table', 'five_gift_amity',
               'map_auto_explore', 'movable_waypoints', 'night_vision', 'auto_pickup', 'quest_refresh', 'phoenix_phasing',
               'banner_save', 'main_island_banners', 'gps', 'gps_entities', 'gps_ui', 'gps_draw', 'gps_markers', 'gps_walk_plan', 'gps_walk_repair', 'gps_walk',
               'chest_fuel', 'discovery_native', 'discovery_locations', 'discovery_upgrades', 'discovery_codex')
    source = ROOT / 'src'
    item = json.loads((source / 'waypoint_item.json').read_text(encoding='utf-8'))
    names = ('settings.gml', 'menu.gml', 'menu_draw.gml', *(f'modules/{module}.gml' for module in modules))
    script = '\n'.join((source / name).read_text(encoding='utf-8') for name in names)
    if args.native_library:
        library = args.native_library.read_bytes()
        pe_offset = int.from_bytes(library[60:64], 'little')
        pe = library[pe_offset:pe_offset + 24]
        if library[:2] != b'MZ' or pe[:6] != b'PE\0\0\x64\x86' or len(pe) != 24 or (pe[23] & 0x20) == 0:
            raise ValueError('--native-library must be a Windows x64 DLL')
        bridge = (source / 'modules/gps_walk_native.gml').read_text(encoding='utf-8')
        digest = hashlib.sha1(library).hexdigest()
        bridge = bridge.replace('@QOL_ROUTE_CACHE_NAME@', f'sirans_qol_route_{digest[:16]}.dll')
        bridge = bridge.replace('@QOL_ROUTE_SHA1@', digest)
        bridge = bridge.replace('@QOL_ROUTE_BINARY@', base64.b64encode(library).decode('ascii'))
        script = bridge + '\n' + script
    script = script.replace('@GPS_NATIVE_ENABLED@', 'true' if args.native_library else 'false')
    discovery = args.discovery_library.read_bytes() if args.discovery_library else b''
    if args.discovery_library:
        pe_offset = int.from_bytes(discovery[60:64], 'little')
        pe = discovery[pe_offset:pe_offset + 24]
        if discovery[:2] != b'MZ' or pe[:6] != b'PE\0\0\x64\x86' or len(pe) != 24 or (pe[23] & 0x20) == 0:
            raise ValueError('--discovery-library must be a Windows x64 DLL')
    digest = hashlib.sha1(discovery).hexdigest()
    script = (script.replace('@QOL_DISCOVERY_NATIVE@', 'true' if discovery else 'false')
              .replace('@QOL_DISCOVERY_SHA1@', digest)
              .replace('@QOL_DISCOVERY_DLL@', f'sirans_qol_discovery_{digest[:16]}.dll')
              .replace('@QOL_DISCOVERY_BINARY@', base64.b64encode(discovery).decode('ascii')))
    script = script.replace('@VERSION@', VERSION).replace('@ITEM_KEY@', item['key'])
    # The native atlas can omit Simplified Chinese glyphs in a Traditional Chinese game.
    glyphs = ''.join(sorted(char for char in set(script) if ord(char) >= 128))
    script = script.replace('@CHINESE_GLYPHS@', glyphs)
    suffix = '_candidate' if args.candidate else ''
    label = ' candidate' if args.candidate else ''
    if args.native_library:
        if args.candidate:
            suffix = '_native' + suffix
        label = ' Windows native' + label
    print(write_package(output / f'SiRans_QoL_{VERSION}{suffix}.zip', 'SiRansQoL@main', 64270,
                        script, f"SiRan's Quality of Life Updates {VERSION}{label}", item))
    if args.example:
        source = (ROOT / 'tests' / 'provider.gml').read_text(encoding='utf-8')
        print(write_package(ROOT / 'verification/QoL_Settings_Example.zip', 'QoLExample@main', 64298,
                            source, 'Independent Mod Settings API example'))


if __name__ == '__main__':
    main()
