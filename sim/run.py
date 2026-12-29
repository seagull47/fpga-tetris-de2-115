"""Run from any directory with Python 3 and Icarus on PATH."""
from pathlib import Path
import os, sys, subprocess, shutil, struct, zlib

root = Path(__file__).resolve().parents[1]
out = root / 'sim/out'
out.mkdir(exist_ok=True)
os.chdir(out)
os.environ.update(TMP=str(out), TEMP=str(out))
if not shutil.which('iverilog'):
    for parent in root.parents:
        local_icarus = parent / 'iverilog' / 'bin'
        if (local_icarus / 'iverilog.exe').is_file():
            os.environ['PATH'] = str(local_icarus) + os.pathsep + os.environ['PATH']
            break
rtl = sorted(Path('../../rtl').glob('*.v'))

base = sorted(Path('../base').glob('*.v'))

def execute(args, require_pass=False):
    result = subprocess.run(args, input=b'', capture_output=True, timeout=360)
    output = (result.stdout + result.stderr).decode(errors='replace').replace('\r','')
    print(output.strip(), flush=True)
    if result.returncode or 'FAIL' in output or (require_pass and 'PASS' not in output):
        raise SystemExit(f'{args[0]} failed or no PASS, rc={result.returncode}')

def save_frame():
    # Lossless file encoding of the 640x480 samples taken from the RTL pins.
    def chunk(tag, data):
        return struct.pack('>I', len(data)) + tag + data + struct.pack('>I',zlib.crc32(tag + data))
    data = Path('video.rgb').read_bytes()
    if len(data)!=640*480*3:
        raise ValueError('incomplete VGA capture')
    raw = b''.join(b'\0'+data[i:i+1920] for i in range(0,len(data),1920))
    header = struct.pack('>2I5B',640,480,8,2,0,0,0)
    Path('preview.png').write_bytes(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',header)+
        chunk(b'IDAT',zlib.compress(raw,9))+chunk(b'IEND',b''))

execute(['iverilog','-g2001','-s','hnu_de2','-tnull',*rtl])
tests = sys.argv[1:] or [tb.stem for tb in sorted(Path('..').glob('tb_*.sv'))]
for t in tests:
    print('Running',t,flush=True)
    execute(['iverilog','-g2012','-I','..','-s',t,'-o',t+'.vvp',*rtl,*base,'../'+t+'.sv'])
    execute(['vvp',t+'.vvp'],True)
    if t=='tb_de2_video':
        save_frame()
print('PASS',len(tests),'testbenches, all commands returned 0')

