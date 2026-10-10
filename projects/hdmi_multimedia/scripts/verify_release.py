"""Check the reviewed candidate's current evidence and quantify headroom.

No build, board download or media writes. Fail closed on missing evidence.
"""
from pathlib import Path
import hashlib,json,re
root=Path(__file__).resolve().parents[1]
workspace=next(p for p in root.parents if (p/'AGENTS.md').exists())
if not root.is_relative_to(workspace/'temp'):
    # All evidence generation stays in the prepared temp workspace.
    import subprocess,sys,runpy
    staged=Path(subprocess.check_output([sys.executable,str(root/'scripts/prepare_workspace.py')],text=True).strip().splitlines()[-1])
    runpy.run_path(str(staged/'scripts/verify_release.py'),run_name='__main__')
    sys.exit(0)
reports=root/'reports';build=root/'build/player'
import runpy
runpy.run_path(str(root/'scripts/check_layout.py'),run_name='__main__')
runpy.run_path(str(root/'scripts/generate_cube.py'),run_name='__main__')
runpy.run_path(str(root/'scripts/check_geometry.py'),run_name='__main__')
runpy.run_path(str(root/'scripts/check_warp_budget.py'),run_name='__main__')
runpy.run_path(str(root/'scripts/analyze_motion.py'),run_name='__main__')
motion=json.loads((reports/'motion_verification.json').read_text())
assert motion['candidate']['max_seam_step_px']==13
assert motion['candidate']['duration_seconds']==60*800*525/25000000
for kind in ['build','sim','peak','bl4']:
    recorded=json.loads((reports/f'{kind}_inputs.json').read_text())
    for path,digest in recorded.items():
        assert hashlib.sha256((root/path).read_bytes()).hexdigest()==digest,f'Stale {kind}: {path}'
tests=['tb_audio_video','tb_commit','tb_control','tb_spi','tb_fat32',
       'tb_fat32_mbr','tb_fat32_bad_bpb','tb_fat32_bad_bmp','tb_fat32_short_sector',
       'tb_fat32_timeout','tb_fat32_short_chain','tb_cube_control','tb_cube_stream',
       'tb_fat32_photo','tb_fat32_empty_photo','tb_control_busy','tb_photo_invalid','tb_framebuffer_rw',
       'tb_cube_stalls','tb_cube_live','tb_cube_peak','tb_cube_bl4']
for test in tests:
    folder='bl4_fixed' if test=='tb_cube_bl4' else 'sim_peak' if test=='tb_cube_peak' else 'sim'
    log=(root/f'build/{folder}/{test}.log').read_text(encoding='utf-8')
    assert re.search(r'^PASS ',log,re.M),test
    assert not re.search(r'Fatal:|\$fatal|ERROR:|FATAL',log),test
    if test=='tb_cube_stream':
        assert 'PASS cube stream:' in log
        assert len(re.findall(r'PASS cube full frame phase=',log))==11
    if test=='tb_cube_live':
        assert 'PASS continuous cube timing: 120 animated full frames' in log
    if test=='tb_cube_peak':
        assert 'PASS cube peak throughput:' in log
        assert len(re.findall(r'PASS cube full frame phase=',log))==5
    if test=='tb_cube_stalls':
        assert 'PASS cube stalls:' in log
        assert len(re.findall(r'PASS cube full frame phase=',log))==10
    if test=='tb_cube_bl4':
        assert 'PASS cube BL4:' in log
        assert len(re.findall(r'PASS cube full frame phase=',log))==5
area=(build/'m0_player_phy.area').read_text(encoding='utf-8')
timing=(build/'m0_player_phy.ts').read_text(encoding='utf-8')
resources={}
# Engineering gate for this increment: >=25% LUT, >=40% registers/BRAM,
# >=50% DSP remaining. Future WAV/FFT/OSD still require their own budgets.
limits={'lut':.75,'reg':.60,'bram':.60,'dsp':.50,'pll':.50}
for name,limit in limits.items():
    m=re.search(rf'^#{name}\s+(\d+)\s+out of\s+(\d+)',area,re.M)
    assert m,name
    used,total=map(int,m.groups());assert used/total<=limit,(name,used,total)
    resources[name]={'used':used,'total':total,'remaining':total-used,'percent':round(used/total*100,2)}
m=re.search(r'SWNS:\s*(-?[\d.]+)ns.*\nHWNS:\s*(-?[\d.]+)ns',timing)
assert m,'Missing timing';setup,hold=map(float,m.groups());assert setup>=0 and hold>=0
build_log=reports/'build_player.log'
log=build_log.read_text(encoding='utf-16' if build_log.read_bytes().startswith(b'\xff\xfe') else 'utf-8-sig')
assert 'M0_PROJECT_BITSTREAM_FINISHED' in log
assert not re.search(r'\bERROR\b|failed command',log,re.I)
paths=json.loads((root/'scripts/source_manifest.json').read_text())
paths+=['constraints/pin.adc','constraints/timing.sdc','project/m0_player.al']
hashes={p:hashlib.sha256((root/p).read_bytes()).hexdigest() for p in paths}
bit=build/'m0_player.bit'
data={'tests':tests,'resources':resources,'setup_wns_ns':setup,'hold_wns_ns':hold,
      'geometry':json.loads((reports/'geometry_motion_verification.json').read_text()),
      'motion':motion,
      'warp_budget':{k:v for k,v in json.loads((reports/'warp_budget.json').read_text()).items() if k!='phases'},
      'flash_fix':{'render_fifo_depth':4096,'old_depth':512,'write_tail_guard_cycles':16,
                   'maximum_tested_extra_return_gap_cycles':1024,'gap_microseconds_at_40MHz':25.6,
                   'invalid_policy':'blank remainder of damaged frame; reset at VS; never repeat stale FIFO data',
                   'board_feedback':'D2-D7 on / D0-D1 off => low nibble 0xC, latched read underflow'},
      'arc_fix':{'vendor_read_group_words':4,'aligned_batch_start':True,'complete_group_tail':True,
                 'extra_words_discarded_by_tags':True,'old_model_reproduced_error':'phase4 pixel2 got000039 expected040039',
                 'command_probe':'Historical candidate evidence: length1/2/3 delayed-valid without READ; length4 one READ; not rerun for path migration',
                 'command_probe_limit':'mapped command netlist, modeled PAD registers, init/timer bypass; no electrical timing or full SDRAM model'},
      'animation':{'projection':'orthographic X with weak perspective Y trapezoids','axis':'Y','direction':'left','a_degrees':[0,-90],
                   'b_degrees':[90,0],'ease':'15 percent quadratic seam ramps; angle=acos((1-2*q)/sqrt(2))-pi/4','a_gain':'1-ease**3','b_gain':'1-(1-ease)**3',
                   'default_frames':60,'default_seconds':60*800*525/25000000},
      'bit_sha256':hashlib.sha256(bit.read_bytes()).hexdigest(),'source_sha256':hashes,
      'limitations':['No board download/test','SDRAM app-interface simulation model; encrypted full-chain simulation not proven',
                     'Inherited external IO timing budget not fully constrained/verified',
                     'Motion peak reduced; LCD response and physical ghosting reduction not measured',
                     'PHOTO retains baseline four-entry limit; 32-entry sorted library/menu/preload are separate work']}
(reports/'verification.json').write_text(json.dumps(data,indent=2,ensure_ascii=False)+'\n',encoding='utf-8')
print(json.dumps({k:v for k,v in data.items() if k!='source_sha256'},indent=2,ensure_ascii=False))
