"""Prepare explicit TD inputs; stage formal sources into temp before building."""
from pathlib import Path
import json, shutil, re,hashlib

root=Path(__file__).resolve().parents[1]
workspace=next(p for p in root.parents if (p/'AGENTS.md').exists())
work=root if root.is_relative_to(workspace/'temp') else workspace/'temp/m0_player_release_work'
if work!=root:
    headers={'global_def.v':work/'ip/sdram/global_def.v','video_define.v':work/'rtl/video/video_define.v'}
    for folder in ['rtl','ip','constraints','project','tb','scripts']:
        for source in (root/folder).rglob('*'):
            if not source.is_file():continue
            if folder=='project' and source.name!='m0_player.al':continue
            destination=work/source.relative_to(root)
            data=source.read_bytes()
            if source.suffix=='.v':
                def relocate(match):
                    name=Path(match.group(1)).name
                    if name not in headers:raise ValueError(f'Unknown include: {name}')
                    return '`include "'+headers[name].as_posix()+'"'
                data=re.sub(r'`include\s+"([^"]+)"',relocate,data.decode('utf-8')).encode('utf-8')
            elif source.name=='m0_player.al':
                data=re.sub(r'(<Project\b[^>]*\bPath=")[^"]*',lambda m:m.group(1)+(work/'project').as_posix(),data.decode('utf-8'),count=1).encode('utf-8')
            destination.parent.mkdir(parents=True,exist_ok=True)
            if not destination.exists() or destination.read_bytes()!=data:destination.write_bytes(data)
    # Record formal input hashes so a later audit can detect unbuilt changes.
    (work/'reports').mkdir(exist_ok=True)
    staged={p.relative_to(root).as_posix():hashlib.sha256(p.read_bytes()).hexdigest()
            for folder in ['rtl','ip','constraints','project','tb','scripts']
            for p in (root/folder).rglob('*') if p.is_file() and 'log' not in p.relative_to(root).parts}
    (work/'reports/formal_inputs.json').write_text(json.dumps(staged,indent=2)+'\n',encoding='utf-8')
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
updated=re.sub(r'(<Project\b[^>]*\bPath=")[^"]*',lambda m:m.group(1)+(work/'project').as_posix(),data,count=1)
if updated!=data:al.write_text(updated,encoding='utf-8')
paths=json.loads((work/'scripts/source_manifest.json').read_text())
for path in paths:
    if not (work/path).is_file():raise FileNotFoundError(path)
sources_text='set source_files {\n'+'\n'.join('{'+(work/p).as_posix()+'}' for p in paths)+'\n}\n'
sources_file=work/'scripts/sources.tcl'
if not sources_file.exists() or sources_file.read_text()!=sources_text:sources_file.write_text(sources_text)
(work/'reports').mkdir(exist_ok=True)
print(work)
