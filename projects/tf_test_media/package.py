from pathlib import Path
import json,zipfile,hashlib,re
root=Path(__file__).resolve().parent
texts=list((root/'TF_CARD/TEXT').glob('*.TXT'))
glyphs=sorted({c for p in texts for c in p.read_text(encoding='utf-8') if '\u4e00'<=c<='\u9fff'})
assert len(glyphs)<=256
(root/'HANZI_SET.txt').write_text(''.join(glyphs)+'\n',encoding='utf-8')
manifest=json.loads((root/'manifest.json').read_text(encoding='utf-8'))
manifest['hanzi_count']=len(glyphs)
for row in manifest['files']:
 p=root/'TF_CARD'/row['file']
 assert hashlib.sha256(p.read_bytes()).hexdigest()==row['sha256']
 assert re.fullmatch(r'[A-Z0-9]{1,8}\.[A-Z0-9]{1,3}',p.name)
 if p.suffix=='.TXT':assert len(p.read_text(encoding='utf-8'))<=256
(root/'manifest.json').write_text(json.dumps(manifest,ensure_ascii=False,indent=2),encoding='utf-8')
archive=root/'TF_TEST_MEDIA.zip'
with zipfile.ZipFile(archive,'w',zipfile.ZIP_DEFLATED) as out:
 for p in sorted((root/'TF_CARD').rglob('*')):
  if p.is_file():out.write(p,p.relative_to(root/'TF_CARD').as_posix())
 for name in ['README.md','HANZI_SET.txt','manifest.json']:out.write(root/name,name)
with zipfile.ZipFile(archive) as inp:
 assert inp.testzip() is None
 assert sum(n.startswith('MUSIC/') for n in inp.namelist())==8
 assert sum(n.startswith('TEXT/') for n in inp.namelist())==8
print('PASS ZIP CRC, file SHA256, 8.3 names and text limits')
print('Archive bytes:',archive.stat().st_size,'Proposed Hanzi:',len(glyphs))
