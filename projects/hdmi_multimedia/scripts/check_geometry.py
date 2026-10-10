"""Independently verify generated ROM against floating-point cube projection."""
from pathlib import Path
import math,re,json
import numpy as np
root=Path(__file__).resolve().parents[1]
rtl=(root/'rtl/control/m0_cube_geometry.v').read_text()
entries=re.findall(r"8'd(\d+):geometry=\{([^}]+)\};",rtl)
assert len(entries)==121
max_error=0;max_y_error=0;max_reads=0;last_seam=640;last_gain=256
for n,body in entries:
    ph=int(n);p=ph/120
    # Integrate a trapezoidal velocity independently, then invert c-s geometry.
    speed=1/.85
    q=speed*p*p/.3 if p<.15 else 1-speed*(1-p)**2/.3 if p>.85 else speed*(p-.075)
    theta=math.acos((1-2*q)/math.sqrt(2))-math.pi/4;e=theta/(math.pi/2)
    c=math.cos(theta);s=math.sin(theta)
    left=320-320*(c+s);edge=320+320*(c-s)
    seam,ia,sa,ib,sb,ga,gb,ea,eb,va,dva,vb,dvb=[int(v) for v in re.findall(r"\d+'d(\d+)",body)]
    if dva>=131072:dva-=262144
    if dvb>=131072:dvb-=262144
    assert seam==max(0,min(640,math.ceil(edge-.5)))
    assert 0<=seam<=last_seam and 0<=ga<=last_gain and 0<=gb<=256
    assert abs(ga/256-(1-e**3))<=.5/256+1e-12
    assert abs(gb/256-(1-(1-e)**3))<=.5/256+1e-12
    assert va==round((9600-320*c-(ia/4096-320)*s)/9280*65536)
    assert vb==round((9600-320*s-(320-ib/4096)*c)/9280*65536)
    assert dva==round(-s*sa/4096/9280*65536) and dvb==round(c*sb/4096/9280*65536)
    last_seam=seam;last_gain=ga
    for x in range(640):
        uv=(ia+x*sa)//4096 if x<seam else (ib+(x-seam)*sb)//4096
        reference=math.floor((x+.5-left)/c) if x<seam else math.floor((x+.5-edge)/s)
        assert 0<=uv<640 and abs(uv-reference)<=1,(ph,x,uv,reference)
        max_error=max(max_error,abs(uv-reference))
        if ph==0 or ph==120:assert uv==x
    if seam:assert ea==(ia+(seam-1)*sa)//4096
    if seam<640:assert eb==(ib+(639-seam)*sb)//4096
    max_reads=max(max_reads,480*((ea-ia//4096+1 if seam else 0)+(eb-ib//4096+1 if seam<640 else 0)))
    dy=2*np.arange(480,dtype=np.int64)[:,None]+1-480
    for face,count,v0,dv in [('a',seam,va,dva),('b',640-seam,vb,dvb)]:
        if not count:continue
        xx=np.arange(count)
        sy=(15728640+(dy*v0//2)+xx*(dy*dv//2))//65536
        ux=(xx+.5-left)/c if face=='a' else (xx+seam+.5-edge)/s
        z=320*c+(ux-320)*s if face=='a' else 320*s+(320-ux)*c
        reference_y=np.floor(240+dy/2*(9600-z)/9280).astype(np.int64)
        error=int(np.max(np.abs(sy-reference_y)))
        assert error<=2,(ph,face,error)
        max_y_error=max(max_y_error,error)
        if ph in [0,120]:assert np.all(sy==np.arange(480)[:,None])
result={'phases':121,'horizontal_samples':77440,'maximum_texel_rounding_difference':max_error,
        'vertical_samples':121*640*480,'maximum_vertical_texel_rounding_difference':max_y_error,
        'old_orthographic_span_upper_bound':max_reads,
        'pass':True}
(root/'reports/geometry_motion_verification.json').write_text(json.dumps(result,indent=2)+'\n')
print('PASS all cube ROM phases: independent floating-point UV reference, monotonic seam/fade, exact endpoints, bounded source spans')


