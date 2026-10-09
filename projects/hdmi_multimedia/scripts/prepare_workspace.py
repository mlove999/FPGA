"""Prepare explicit TD inputs; stage formal sources into temp before building."""
from pathlib import Path
import json, shutil, re

root=Path(__file__).resolve().parents[1]
workspace=next(p for p in root.parents if (p/'AGENTS.md').exists())
work=root if root.is_relative_to(workspace/'temp') else workspace/'temp/m0_player_fixed_work'
if work!=root:
    for folder in ['rtl','ip','constraints','project','tb','scripts']:
        shutil.copytree(root/folder,work/folder,dirs_exist_ok=True)
headers={'global_def.v':work/'ip/sdram/global_def.v','video_define.v':work/'rtl/video/video_define.v'}
for folder in ['rtl','ip']:
    for p in (work/folder).rglob('*.v'):
        data=p.read_text(encoding='utf-8')
        def include(match):
            name=Path(match.group(1)).name
            if name not in headers:raise ValueError(f'Unknown include: {match.group(1)}')
            return '`include "'+headers[name].as_posix()+'"'
        updated=re.sub(r'`include\s+"([^"]+)"',include,data)
        if updated!=data:p.write_text(updated,encoding='utf-8')
al=work/'project/m0_player.al'
data=al.read_text(encoding='utf-8')
data=re.sub(r'(<Project\b[^>]*\bPath=")[^"]*',lambda m:m.group(1)+(work/'project').as_posix(),data,count=1)
al.write_text(data,encoding='utf-8')
paths=json.loads((work/'scripts/source_manifest.json').read_text())
for path in paths:
    if not (work/path).is_file():raise FileNotFoundError(path)
(work/'scripts/sources.tcl').write_text('set source_files {\n'+'\n'.join('{'+(work/p).as_posix()+'}' for p in paths)+'\n}\n')
(work/'reports').mkdir(exist_ok=True)
print(work)
