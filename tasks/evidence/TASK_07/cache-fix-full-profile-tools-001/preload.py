#!/usr/bin/env python3
"""Validate actual early module callback trace against frozen source bindings."""
import hashlib
import json
from pathlib import Path

SOURCE_SHA = {
    'reference': {
        'FEATURE': '2ac0ece89d5c8725da15bad545937065b6e946e56fd08a35a624a0a5bccb731a',
        'THMDATA': 'dfaa91e286febf2ce786f1259dd635d6593dd59bc15b60db4c87ccb077a6ac12',
        'KNN': 'c5686f634e4179e0f2c3da98576f5f9355341fde6e0fe71edea040e8bf895d46',
    },
    'candidate': {
        'FEATURE': '2ac0ece89d5c8725da15bad545937065b6e946e56fd08a35a624a0a5bccb731a',
        'THMDATA': '1668a0186f0b62cc1be206375dda47cdc0a2777f066f700e177f6d349d5ba383',
        'KNN': 'c5686f634e4179e0f2c3da98576f5f9355341fde6e0fe71edea040e8bf895d46',
    },
}
BOOT_SHA = 'cb57a53fe4a04ec861ad4318583111f7fabd1d5f4057527270aa7afdc97b0ff9'


def validate_bindings(authority, env, inputs):
    """Bind the approved per-arm map to the exact executable environment."""
    if (not isinstance(authority, dict) or set(authority) != {'variant', 'modules'} or
            authority['variant'] not in SOURCE_SHA or
            not isinstance(authority['modules'], dict) or
            set(authority['modules']) != {'FEATURE', 'THMDATA', 'KNN', 'BOOT', 'SELFTEST'}):
        raise ValueError('invalid preload binding authority')
    seen = set()
    for key, item in authority['modules'].items():
        if not isinstance(item, dict) or set(item) != {'stem', 'source', 'sha256'}:
            raise ValueError('invalid preload binding: ' + key)
        stem, source, digest = item['stem'], item['source'], item['sha256']
        stem_key = 'TASK07_BOOT_MODULE' if key == 'BOOT' else 'TASK07_' + key + '_STEM'
        source_key = 'TASK07_BOOT_SOURCE' if key == 'BOOT' else 'TASK07_' + key + '_SOURCE'
        if (not isinstance(stem, str) or not isinstance(source, str) or
                not Path(stem).is_absolute() or source != stem + '.sml' or
                str(Path(source).resolve(strict=True)) != source or
                env.get(stem_key) != stem or env.get(source_key) != source or
                stem in seen or source not in inputs or
                hashlib.sha256(inputs[source]).hexdigest() != digest):
            raise ValueError('preload stem/source differs: ' + key)
        seen.add(stem)
        expected = BOOT_SHA if key == 'BOOT' else SOURCE_SHA[authority['variant']].get(key)
        if expected is not None and digest != expected:
            raise ValueError('preload source version differs: ' + key)
    return authority['variant']


def pairs(items):
    result = {}
    for key, value in items:
        if key in result:
            raise ValueError('duplicate JSON key')
        result[key] = value
    return result


def validate(raw, initial, closure, inputs, bootstrap, bindings):
    if not raw.endswith(b'\n'):
        raise ValueError('incomplete preload trace')
    rows = [json.loads(line, object_pairs_hook=pairs) for line in raw.splitlines()]
    if len(rows) != 6 or rows[0].get('kind') != 'initial' or rows[4].get('kind') != 'before-selftest':
        raise ValueError('preload trace order differs')
    if (set(rows[0]) != {'kind', 'modules'} or set(rows[4]) != {'kind', 'modules'} or
            not all(isinstance(row['modules'], list) and
                    all(isinstance(x, str) and x for x in row['modules'])
                    for row in (rows[0], rows[4]))):
        raise ValueError('preload snapshot schema differs')
    if not isinstance(initial, dict) or set(initial) != {'modules'}:
        raise ValueError('initial heap snapshot differs')
    if set(rows[0]['modules']) & {'mlFeature', 'mlThmData', 'mlNearestNeighbor', 'RunSelftest'}:
        raise ValueError('target module already in initial heap')
    if set(rows[0]['modules']) - {'boot'} != set(initial['modules']) - {'selftest', 'RunSelftest'}:
        raise ValueError('initial loaded modules differ')
    if 'RunSelftest' in rows[4]['modules']:
        raise ValueError('selftest already loaded')
    if (set(rows[4]['modules']) - {'boot', 'RunSelftest'} !=
            set(bootstrap['initial_loaded']) - {'boot', 'RunSelftest'}):
        raise ValueError('post-preload/bootstrap loaded modules differ')
    if not isinstance(closure, dict) or set(closure) != {'sources'} or not isinstance(closure['sources'], dict):
        raise ValueError('preload closure differs')
    module_rows = rows[1:4] + [rows[5]]
    expected_sources = {name: bindings['modules'][key]['source'] for name, key in
                        (('mlFeature', 'FEATURE'), ('mlThmData', 'THMDATA'),
                         ('mlNearestNeighbor', 'KNN'), ('RunSelftest', 'SELFTEST'))}
    for row, name in zip(module_rows, ('mlFeature', 'mlThmData', 'mlNearestNeighbor',
                                       'RunSelftest'), strict=True):
        if (set(row) != {'kind', 'name', 'sources', 'canonical_sources'} or
                row['kind'] != 'module' or row['name'] != name or
                not isinstance(row['sources'], list) or not row['sources'] or
                not isinstance(row['canonical_sources'], list) or
                len(row['sources']) != len(row['canonical_sources'])):
            raise ValueError('preload module schema differs')
        if expected_sources[name] not in row['canonical_sources']:
            raise ValueError('requested source not observed: ' + name)
        for logical, canonical in zip(row['sources'], row['canonical_sources'], strict=True):
            item = closure['sources'].get(logical)
            if (not isinstance(logical, str) or not isinstance(canonical, str) or
                    not isinstance(item, dict) or set(item) != {'path', 'sha256'} or
                    item['path'] != canonical or not Path(canonical).is_absolute() or
                    str(Path(canonical).resolve(strict=True)) != canonical or
                    canonical not in inputs or
                    hashlib.sha256(inputs[canonical]).hexdigest() != item['sha256']):
                raise ValueError('preload callback differs: ' + str(logical))
    return {'modules': 4, 'callbacks': sum(len(row['sources']) for row in module_rows),
            'sha256': hashlib.sha256(raw).hexdigest(),
            'scope': 'observed early loader callbacks, not arbitrary dynamic reads'}
