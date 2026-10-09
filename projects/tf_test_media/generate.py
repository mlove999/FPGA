"""Generate original synthetic PCM audio and UTF-8 subtitle fixtures, without touching TF."""
from pathlib import Path
from array import array
import math, wave, json, hashlib, sys, zipfile

root=Path(__file__).resolve().parent
card=root/'TF_CARD';music=card/'MUSIC';textdir=card/'TEXT'
music.mkdir(parents=True,exist_ok=True);textdir.mkdir(parents=True,exist_ok=True)
rate=48000;pi=math.pi
def sine(f,t):return math.sin(2*pi*f*t)
notes=[261.6256,293.6648,329.6276,349.2282,391.9954,440,493.8833,523.2511]
def scale(t):
    step=int(t/.75);u=t%.75
    f=notes[(step if step%16<8 else 15-step%16)%8]
    env=min(1,u/.02,max(0,(.72-u)/.08))
    return .5*env*sine(f,u)
def sweep(t):
    lo,hi,d=80,12000,24
    k=math.log(hi/lo)/d
    return .5*math.sin(2*pi*lo*math.expm1(k*t)/k)
def rhythm(t,ch):
    beat=int(t/.5);u=t%.5
    melody=[0,2,4,7,4,2,1,3,5,7,5,3,2,4,6,7]
    f=notes[melody[beat%16]]
    lead=.23*math.exp(-5*u)*sine(f,u)
    bass=.18*math.exp(-7*u)*sine([130.8128,110,87.3071,97.9989][(beat//4)%4],u)
    tick=.04*math.exp(-90*u)*sine(3000,u)
    return bass+tick+lead*(1 if ch==0 else .8)
specs=[
 ('MUSIC01.WAV',1,20,'1kHz正弦，单声道；基础采样/频谱定位',lambda t,c:.5*sine(1000,t)),
 ('MUSIC02.WAV',2,20,'左440Hz、右880Hz；立体声与单声道混合',lambda t,c:.45*sine(440 if c==0 else 880,t)),
 ('MUSIC03.WAV',1,24,'循环音阶；峰值随音符改变',lambda t,c:scale(t)),
 ('MUSIC04.WAV',1,24,'80Hz到12kHz对数扫频；检查频谱移动',lambda t,c:sweep(t)),
 ('MUSIC05.WAV',2,20,'250Hz、1kHz、4kHz、8kHz四音叠加；多峰',lambda t,c:sum(.14*sine(f,t) for f in [250,1000,4000,8000])),
 ('MUSIC06.WAV',1,20,'1kHz分五档幅度，每档4秒；幅度/音量响应',lambda t,c:[.05,.10,.20,.40,.65][min(4,int(t/4))]*sine(1000,t)),
 ('MUSIC07.WAV',2,60,'原创合成旋律与节拍；轮播连续音乐演示',rhythm),
 ('MUSIC08.WAV',2,10,'全零静音；静音/频谱回落/无噪声检查',lambda t,c:0),
]
manifest=[]
for name,channels,seconds,description,signal in specs:
    count=rate*seconds
    with wave.open(str(music/name),'wb') as out:
        out.setnchannels(channels);out.setsampwidth(2);out.setframerate(rate)
        for start in range(0,count,rate):
            data=array('h')
            for n in range(start,min(count,start+rate)):
                t=n/rate
                fade=min(1,n/(rate*.02),(count-1-n)/(rate*.02))
                for ch in range(channels):
                    value=signal(t,ch)*fade
                    assert abs(value)<1,'Generator would clip'
                    data.append(round(value*32767))
            if sys.byteorder!='little':data.byteswap()
            out.writeframes(data.tobytes())
    manifest.append({'file':'MUSIC/'+name,'channels':channels,'rate':rate,'bits':16,'seconds':seconds,'purpose':description})

texts={
 'TEXT01.TXT':'HDMI FPGA PLAYER | PHOTO + MUSIC + TEXT + FFT | EG4S20 + M0',
 'TEXT02.TXT':'欢迎使用多媒体播放器。照片与音乐同步展示，字幕和频谱让画面更加生动。',
 'TEXT03.TXT':'欢迎来到校园多媒体展示。这里可以播放照片、欣赏音乐、查看频谱，也可以通过矩阵键盘选择文件和调整设置。让文字从屏幕右侧缓缓进入，再向左侧连续滚动。图片切换时音乐继续播放，字幕保持独立，祝你观看愉快。',
 'TEXT04.TXT':'0123456789 ABCDEFGHIJKLMNOPQRSTUVWXYZ abcdefghijklmnopqrstuvwxyz ! ? , . : ; + - = / ( ) [ ] 48kHz 16bit 640x480',
 'TEXT05.TXT':'PHOTO01 BMP | MUSIC07 WAV | 音量50 | 自动轮播5秒 | 左滑切换1秒 | 字幕在上方，频谱在下方。',
 'TEXT06.TXT':'第一行：固定字幕测试。\n第二行：照片与音乐播放。\n第三行：此行用于测试两行限制与省略提示。',
 'TEXT07.TXT':'未知字符测试：𠮷 🚀 Ω。已支持的文字正常显示，未收入字库的字符显示占位符。',
}
seed='长文本边界测试：照片音乐字幕频谱，ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789。'
texts['TEXT08.TXT']=(seed*10)[:256]
for name,content in texts.items():
    assert len(content)<=256
    (textdir/name).write_bytes(content.encode('utf-8'))
    manifest.append({'file':'TEXT/'+name,'encoding':'UTF-8 without BOM','characters':len(content),'bytes':len(content.encode('utf-8'))})
# Supply a proposed glyph inventory for ordinary fixtures, not a font or hardware promise.
glyphs=sorted({ch for s in texts.values() for ch in s if '\u4e00'<=ch<='\u9fff'})
assert len(glyphs)<=256
(root/'HANZI_SET.txt').write_text(''.join(glyphs)+'\n',encoding='utf-8')

verification=[]
for spec in specs:
    name,channels,seconds,_,_=spec
    with wave.open(str(music/name),'rb') as inp:
        assert (inp.getframerate(),inp.getsampwidth(),inp.getnchannels(),inp.getnframes(),inp.getcomptype())==(rate,2,channels,rate*seconds,'NONE')
        raw=inp.readframes(inp.getnframes())
    data=array('h');data.frombytes(raw)
    if sys.byteorder!='little':data.byteswap()
    peak=max(abs(x) for x in data)
    assert peak<32767
    if name=='MUSIC08.WAV':assert peak==0
    freq=[]
    if name in ['MUSIC01.WAV','MUSIC02.WAV']:
        for c in range(channels):
            channel=data[rate*channels+c:rate*2*channels:channels]
            crosses=sum(a<=0<b for a,b in zip(channel,channel[1:]))
            target=1000 if name=='MUSIC01.WAV' else [440,880][c]
            assert abs(crosses-target)<=1,(name,c,crosses)
            freq.append(crosses)
    verification.append({'file':name,'frames':rate*seconds,'peak_abs':peak,'estimated_hz_by_one_second_crossings':freq})
for name in texts:
    b=(textdir/name).read_bytes();assert not b.startswith(b'\xef\xbb\xbf')
    assert len(b.decode('utf-8'))<=256
assert len((textdir/'TEXT08.TXT').read_text(encoding='utf-8'))==256
for row in manifest:
    row['sha256']=hashlib.sha256((card/row['file']).read_bytes()).hexdigest()
(root/'manifest.json').write_text(json.dumps({'files':manifest,'hanzi_count':len(glyphs),'verification':verification},ensure_ascii=False,indent=2),encoding='utf-8')
print(f'PASS: {len(specs)} WAV files, {len(texts)} UTF-8 texts, {len(glyphs)} proposed Hanzi; PCM headers/peaks/tones/lengths verified.')
