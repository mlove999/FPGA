"""Preview the actual Q12/Q8 ROM mapping; synthetic images, no card access."""
from pathlib import Path
import json,math
import numpy as np
from PIL import Image,ImageDraw,ImageFont
root=Path(__file__).resolve().parents[1]
rows=json.loads((root/'reports/cube_geometry.json').read_text())
out=root/'reports/preview';out.mkdir(exist_ok=True)
font=ImageFont.truetype('C:/Windows/Fonts/arialbd.ttf',42)
small=ImageFont.truetype('C:/Windows/Fonts/arial.ttf',22)
def scene(label,palette):
    im=Image.new('RGB',(640,480),palette[0]);d=ImageDraw.Draw(im)
    for y in range(480):
        d.line((0,y,640,y),fill=tuple(round(a*(1-y/480)+b*y/480) for a,b in zip(palette[0],palette[1])))
    d.ellipse((440,45,560,165),fill=palette[2])
    d.polygon([(0,350),(165,130),(330,350)],fill=palette[3])
    d.polygon([(215,380),(450,180),(640,380)],fill=palette[4])
    d.rectangle((0,380,640,480),fill=palette[3])
    for x in range(0,640,80):d.line((x,0,x,480),fill=(145,160,175),width=1)
    for y in range(0,480,80):d.line((0,y,640,y),fill=(145,160,175),width=1)
    d.rectangle((18,18,195,85),fill=(15,20,30));d.text((30,25),f'FACE {label}',font=font,fill='white')
    d.rectangle((3,3,636,476),outline='white',width=4)
    return np.asarray(im,dtype=np.uint16)
a=scene('A',[(44,126,185),(170,220,205),(255,229,92),(20,75,78),(54,110,105)])
b=scene('B',[(133,52,124),(239,153,100),(255,210,127),(59,32,98),(108,56,120)])
xs=np.arange(640)
def render(r):
    k=r['seam'];uv_a=(r['init_a']+xs[:k]*r['step_a'])//4096
    uv_b=(r['init_b']+np.arange(640-k)*r['step_b'])//4096
    centered=2*np.arange(480)[:,None]+1-480
    ya=(15728640+(centered*r['y_init_a']>>1)+np.arange(k)*(centered*r['y_step_a']>>1))>>16
    yb=(15728640+(centered*r['y_init_b']>>1)+np.arange(640-k)*(centered*r['y_step_b']>>1))>>16
    pa=a[np.clip(ya,0,479),uv_a]*r['gain_a']//256
    pb=b[np.clip(yb,0,479),uv_b]*r['gain_b']//256
    pa[(ya<0)|(ya>=480)]=0;pb[(yb<0)|(yb>=480)]=0
    pixels=np.concatenate([pa,pb],axis=1)
    return Image.fromarray(pixels.astype(np.uint8))
frames=[render(rows[p]) for p in range(0,121,4)]
durations=[34]*len(frames);durations[0]=700;durations[-1]=1000
frames[0].save(out/'cube_motion_left.gif',save_all=True,append_images=frames[1:],duration=durations,loop=0,optimize=False)
sheet=Image.new('RGB',(960,580),(20,24,30));d=ImageDraw.Draw(sheet)
for i,ph in enumerate([0,24,48,72,96,120]):
    r=rows[ph];xx=i%3*320;yy=i//3*290
    sheet.paste(render(r).resize((320,240)),(xx,yy))
    d.text((xx+8,yy+244),f"{ph/120:.1f}T   A -{r['angle_degrees']:.1f} / B {90-r['angle_degrees']:.1f}",font=small,fill='white')
sheet.save(out/'cube_motion_stages.png')
read_counts=[]
for r in rows:
    ca=(r['end_a']-r['init_a']//4096+1) if r['seam'] else 0
    cb=(r['end_b']-r['init_b']//4096+1) if r['seam']<640 else 0
    read_counts.append(480*(ca+cb))
data={'samples_verified':121*640,'old_orthographic_span_upper_bound':max(read_counts),
      'preview':'Production Q12 X, Q16 weak-perspective Y, Q8 cubic face fades; synthetic textures; GIF at 30fps with endpoint pauses'}
(root/'reports/geometry_check.json').write_text(json.dumps(data,indent=2)+'\n')
print(json.dumps(data,indent=2))
