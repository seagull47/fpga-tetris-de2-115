from pathlib import Path
import re,hashlib
p=Path(__file__).resolve().parent
def read(ext):
    return (p/'output_files'/('hnu_de2.'+ext)).read_text(errors='replace')
qsf=(p/'hnu_de2.qsf').read_text()
pins={port:ball for ball,port in re.findall(r'set_location_assignment PIN_(\w+) -to (\S+)',qsf)}
fit=read('fit.summary')
assert 'Fitter Status : Successful' in fit and 'Device : EP4CE115F29C7' in fit
assert len(pins)==len(set(pins.values()))==44 and re.search(r'Total pins : 44 /',fit)
for line in read('pin').splitlines():
    f=[x.strip() for x in line.split(':')]
    name=f[0]
    if name in pins:
        assert pins.pop(name)==f[1] and f[6]=='Y',line
        assert f[3]==('3.3-V LVTTL' if name.startswith(('VGA','CLOCK')) else '2.5 V'),line
assert not pins,pins
sta=read('sta.rpt')
for kind in ['Clocks','Input Ports','Output Ports']:
    assert re.search('Unconstrained '+kind+r'\s*;\s*0\s*;\s*0\s*;',sta),kind
assert re.search(r'clk25\s*;\s*Generated\s*;\s*40\.000',sta)
slack=[float(s) for s in re.findall(r'Slack\s*:\s*([-\d.]+)',read('sta.summary'))]
assert slack and min(slack)>=0
print('PASS 44 pins, IO standards, clocks, min slack',min(slack),'ns')
print('SOF SHA256',hashlib.sha256((p/'output_files/hnu_de2.sof').read_bytes()).hexdigest())
