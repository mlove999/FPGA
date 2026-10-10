"""Record exact inputs before tools run, so verification cannot accept stale results."""
from pathlib import Path
import hashlib,json,sys
root=Path(__file__).resolve().parents[1]
kind=sys.argv[1]
if kind=='build':
    paths=json.loads((root/'scripts/source_manifest.json').read_text())
    paths+=['ip/sdram/global_def.v','rtl/video/video_define.v','constraints/pin.adc',
            'constraints/timing.sdc','project/m0_player.al','scripts/build_project.tcl','scripts/io_timing.tcl']
elif kind=='probe':
    paths=['scripts/probe_sdram.tcl','scripts/run_probe.ps1','scripts/make_probe_model.py',
           'scripts/probe/tb_sdram_commands.sv','build/sdram_probe/controller_gate.v',
           'build/sdram_probe/probe_pad_model.v','build/sdram_probe/seq_model.v',
           'ip/sdram/sdr_as_ram.enc.v','ip/sdram/sdr_wrrd.enc.v','ip/sdram/sdr_init_ref.enc.v','ip/sdram/global_def.v']
elif kind=='bl4':
    paths=['rtl/framebuffer/m0_cube_reader.v','rtl/control/m0_cube_geometry.v','rtl/video/video_delay.v',
           'ip/read_fifo/afifo_32_16_256.v','tb/tb_cube_bl4.sv','scripts/run_bl4.ps1']
elif kind in ['sim','peak']:
    paths=[p.relative_to(root).as_posix() for folder in ['rtl','tb']
           for p in (root/folder).rglob('*') if p.suffix in ['.v','.sv']]
    paths+=['ip/read_fifo/afifo_32_16_256.v','ip/write_fifo/afifo_16_32_256.v','scripts/sim_staged.ps1']
    if kind=='peak':paths+=['scripts/run_peak.ps1']
else:raise ValueError(kind)
hashes={p:hashlib.sha256((root/p).read_bytes()).hexdigest() for p in sorted(set(paths))}
(root/f'reports/{kind}_inputs.json').write_text(json.dumps(hashes,indent=2)+'\n',encoding='utf-8')
