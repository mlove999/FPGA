from pathlib import Path
import json,re
from PIL import Image,ImageDraw
r=Path(__file__).resolve().parents[1]
old=json.loads((r/'scripts/data/motion_baseline.json').read_text())
new=json.loads((r/'reports/cube_geometry.json').read_text())
(r/'reports/preview').mkdir(parents=True,exist_ok=True)
# Tie the measured metadata to the exact quantized production ROM.
entries=re.findall(r"8'd(\d+):geometry=\{([^}]+)\};",(r/'rtl/control/m0_cube_geometry.v').read_text())
assert len(entries)==len(new)==121
keys=['seam','init_a','step_a','init_b','step_b','gain_a','gain_b','end_a','end_b',
      'y_init_a','y_step_a','y_init_b','y_step_b']
for phase,body in entries:
 values=[int(v) for v in re.findall(r"\d+'d(\d+)",body)]
 assert all(v==new[int(phase)][key]%(1<<width) for key,v,width in
            zip(keys,values,[10,22,22,22,22,9,9,10,10,18,18,18,18]))
def metrics(rows):
 steps=[rows[i]['seam']-rows[i+2]['seam'] for i in range(0,120,2)]
 return {'duration_frames':60,'duration_seconds':1.008,'max_seam_step_px':max(steps),'mean_seam_step_px':sum(steps)/60,'max_angle_step_degrees':max(rows[i+2]['angle_degrees']-rows[i]['angle_degrees'] for i in range(0,120,2)),'max_gain_step_q8':max(abs(rows[i+2]['gain_a']-rows[i]['gain_a']) for i in range(0,120,2))}
data={'baseline':metrics(old),'candidate':metrics(new),'board_result':'not tested','interpretation':'Lower peak motion; no measured LCD response or verified physical ghost reduction'}
assert data['candidate']['max_seam_step_px']<=13
assert len(new)==121
assert data['candidate']['duration_frames']==data['baseline']['duration_frames']==60
assert data['candidate']['duration_seconds']==data['baseline']['duration_seconds']==1.008
im=Image.new('RGB',(900,460),(24,28,34));d=ImageDraw.Draw(im)
d.text((35,20),'60 frames / 1.008 s: common cube-edge movement per display frame',fill='white')
for v in [0,5,10,15,20]:
 y=380-v*15;d.line((55,y,850,y),fill=(65,70,80));d.text((25,y-5),str(v),fill='white')
for rows,color,label,ytext in [(old,(245,159,76),'Previous: peak 18 px/frame',55),(new,(72,210,170),'New: peak 13 px/frame',80)]:
 pts=[(55+i*795/59,380-(rows[i*2]['seam']-rows[i*2+2]['seam'])*15) for i in range(60)]
 d.line(pts,fill=color,width=3);d.text((580,ytext),label,fill=color)
d.text((55,407),'START',fill='white');d.text((810,407),'END',fill='white')
im.save(r/'reports/preview/motion_comparison.png')
(r/'reports/motion_verification.json').write_text(json.dumps(data,indent=2)+'\n',encoding='utf-8')
print(data)
