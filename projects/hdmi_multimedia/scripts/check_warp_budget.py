"""Conservative work estimate for every phase, using production Q12/Q16 geometry.

Raw spans within each constant-source-Y run are split at 128/page boundaries.
This slightly overcounts skipped texels at batch restarts. Not a physical STA test.
"""
from pathlib import Path
import json,math
import numpy as np
root=Path(__file__).resolve().parents[1]
results=[]
for r in json.loads((root/'reports/cube_geometry.json').read_text()):
    total_raw=total_batches=total_black=0
    for face,count in [('a',r['seam']),('b',640-r['seam'])]:
        if not count:continue
        xs=np.arange(count,dtype=np.int64)
        uv=(r[f'init_{face}']+xs*r[f'step_{face}'])//4096
        for row in range(480):
            dy=2*row+1-480
            sy=(15728640+(dy*r[f'y_init_{face}']//2)+xs*(dy*r[f'y_step_{face}']//2))//65536
            cuts=np.r_[0,np.flatnonzero(np.diff(sy)!=0)+1,count]
            for start,end in zip(cuts[:-1],cuts[1:]):
                yy=int(sy[start]);lo=int(uv[start]);hi=int(uv[end-1])
                if yy<0 or yy>=480:total_black+=int(end-start);continue
                assert 0<=lo<=hi<=639
                # Real controller is BL4: include prefix and tail discard words.
                lo=lo//4*4;hi=(hi//4+1)*4-1
                total_raw+=hi-lo+1
                addr=yy*640+lo;last=yy*640+hi
                while addr<=last:
                    n=min(128,256-addr%256,last-addr+1)
                    total_batches+=1;addr+=n
    # 20 idle/control cycles per returned batch plus row/face setup allowance.
    cycles=total_raw+20*total_batches+total_black+480*8
    results.append(dict(phase=r['phase'],raw_upper_bound=total_raw,batches_upper_bound=total_batches,
                        black_pixels=total_black,cycles_estimate=cycles))
report={'phases':results,'maximum_raw_upper_bound':max(v['raw_upper_bound'] for v in results),
        'worst_phase':max(results,key=lambda v:v['cycles_estimate']),
        'available_memory_cycles_per_display_frame':672000,
        'note':'Work estimate excludes refresh/writes; real testbench latency/stalls and board measurement are required'}
(root/'reports/warp_budget.json').write_text(json.dumps(report,indent=2)+'\n')
print(json.dumps({k:v for k,v in report.items() if k!='phases'},indent=2))
