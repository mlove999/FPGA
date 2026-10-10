"""Check explicit HDL dependencies, TD file references and include targets."""
from pathlib import Path
import json, re, xml.etree.ElementTree as ET

root=Path(__file__).resolve().parents[1]
paths=json.loads((root/'scripts/source_manifest.json').read_text())
assert len(paths)==len(set(paths)), 'Repeated source path'
assert all((root/p).is_file() for p in paths), 'Missing synthesis input'
al=root/'project/m0_player.al'
project=ET.fromstring(al.read_text(encoding='utf-8').replace('UsedInP&R','UsedInP&amp;R'))
assert project.findtext('HardWare/Device')=='EG4S20BG256'
assert project.findtext('TOP_MODULE/MODULE')=='top'
assert Path(project.get('Path')).resolve()==al.parent.resolve(), 'Project Path is stale'
refs=[f.get('Path') for f in project.findall('Source_Files/*/File')]
assert all((al.parent/p).is_file() for p in refs), 'Missing TD input'
listed={ (al.parent/f.get('Path')).resolve() for f in project.findall('Source_Files/Verilog/File') }
assert all((root/p).resolve() in listed for p in paths if p!='rtl/top/top_diag.v'), 'CLI source absent in TD project'
assert (root/'rtl/top/top_diag.v').resolve() not in listed, 'Diagnostic wrapper must not become a GUI parent of top'
assert project.findtext('TOP_MODULE/LABEL') in ['', 'top'], 'GUI top instance path is wrong'
for f in project.findall('Source_Files/Verilog/File'):
    if f.findall('FileInfo/Attr[@Name="AutoExcluded"]'):
        assert Path(f.get('Path')).name in ['video_define.v','global_def.v'], 'Required module excluded from GUI synthesis'
for path in paths:
 text=(root/path).read_text(encoding='utf-8',errors='replace')
 for target in re.findall(r'^\s*`include\s+"([^"]+)"',text,re.M):
  include=Path(target)
  if not include.is_absolute():include=(root/path).parent/include
  assert include.is_file(), f'Missing include {target}'
  assert include.resolve().is_relative_to(root.resolve()), f'External include dependency {target}'
mods=[]
for path in paths:
 mods+=re.findall(r'^\s*module\s+(\w+)',(root/path).read_text(encoding='utf-8',errors='replace'),re.M)
# FIFO generators repeat local helper definitions; TD supports their original scoped form.
assert mods.count('top')==1 and mods.count('sdram')==1 and mods.count('key_press_debounce')==1
print(f'PASS layout: {len(paths)} HDL inputs, {len(refs)} TD references; includes/device/top checked')
