"""Optional standard-library audit of the untouched handoff and portable project."""
import hashlib
import json
import sys
from pathlib import Path

game = Path(__file__).resolve().parents[1]
reference = game.parent / 'Guidengji_Chapter1_Design_Art_v1'
sha = lambda path: hashlib.sha256(path.read_bytes()).hexdigest()
rows = []
approved_changes = {'data/combat.json', 'data/level_registry.json', 'data/level_01.json'}
for directory in ['assets', 'data']:
    for original in sorted((reference / directory).rglob('*')):
        if original.is_file() and original.suffix in ['.png', '.json']:
            relative = original.relative_to(reference)
            copied = game / relative
            rows.append({'path': relative.as_posix(), 'sha256': sha(original),
                         'identical': copied.is_file() and sha(copied) == sha(original),
                         'approved_config_change': relative.as_posix() in approved_changes})
usable = list((game / 'assets' / 'characters').rglob('*.png'))
usable += list((game / 'assets' / 'ui').glob('*.png'))
usable += list((game / 'assets' / 'environment').glob('*.png'))
registry = json.loads((game / 'data' / 'level_registry.json').read_text(encoding='utf-8'))
scenes_ok = all(not item['enabled'] or (game / item['scene_path'].removeprefix('res://')).is_file()
                for item in registry['levels'])
config_ok = all(isinstance(json.loads((game / path).read_text(encoding='utf-8')), dict) for path in approved_changes)
report = {'passed': all(row['identical'] or row['approved_config_change'] for row in rows) and len(usable) == 35 and scenes_ok and config_ok,
          'copied_file_count': len(rows), 'usable_png_count': len(usable),
          'approved_config_changes': sorted(approved_changes),
          'all_original_pngs_unchanged': all(row['identical'] for row in rows if row['path'].endswith('.png')),
          'enabled_registry_scenes_exist': scenes_ok, 'files': rows}
(game / 'validation' / 'feedback_v1' / 'content_integrity.json').write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding='utf-8')
print(json.dumps({key: value for key, value in report.items() if key != 'files'}, ensure_ascii=False))
sys.exit(0 if report['passed'] else 1)
