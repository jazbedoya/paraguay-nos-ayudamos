"""Regenera index.html y admin/Code.gs con los datos de semilla.json.
Uso: python3 herramientas/build.py   (desde la raíz del repositorio)"""
import json, pathlib
root = pathlib.Path(__file__).resolve().parent.parent
h = root / 'herramientas'
seed = json.loads((h / 'semilla.json').read_text(encoding='utf-8'))
inline = json.dumps(seed, ensure_ascii=False, separators=(',', ':')).replace('</', '<\\/')
(root / 'index.html').write_text((h / 'plantilla-index.html').read_text(encoding='utf-8').replace('/*SEED*/', inline), encoding='utf-8')
(root / 'admin' / 'Code.gs').write_text((h / 'plantilla-Code.gs').read_text(encoding='utf-8').replace('/*SEED*/', json.dumps(seed, ensure_ascii=False, indent=2)), encoding='utf-8')
print('Listo: index.html y admin/Code.gs regenerados.')
