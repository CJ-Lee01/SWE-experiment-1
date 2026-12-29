from pathlib import Path
from hashlib import sha256
import re
root = Path(__file__).resolve().parent
for line in (root/'inputs.txt').read_text(encoding='utf-8').splitlines():
    h, path = line.split()
    assert sha256((root.parent/'experiment005'/path.replace(chr(92),'/')).read_bytes()).hexdigest().upper()==h
for label in 'ab':
    c=(root.parent/'experiment005'/'runs'/label.upper()/'subject.c').read_text(encoding='utf-8')
    rt=(root/'slot005b/src'/f'{label}.rt').read_text(encoding='utf-8')
    safety=(root/'safety/slot005b/src'/f'{label}.rt').read_text(encoding='utf-8')
    assert re.sub('    ensures .*\n','',rt)==safety
    guard='data >= 0 && data < 10' if label=='a' else 'data < 10'
    assert 'if ('+guard+')' in c.replace('(10)','10') and 'if '+guard+' {' in rt
    assert 'int buffer[10] = { 0 };' in c and 'buffer[data] = 1;' in c
    assert 'for(i = 0; i < 10; i++)' in c and 'printIntLine(buffer[i]);' in c
    assert 'data: i32' in rt and '[0; 10]' in rt and 'buffer[data as usize] = 1;' in rt
    assert re.findall(r'buffer\[(\d+)\]',rt)==list('0123456789') and 'None' in rt
    assert 'result ≡ specs.expected «data»' in rt
spec=(root/'slot005b/specs/Lib.antt').read_text(encoding='utf-8')
rows=re.findall(r'^at (.*?) =\s+\[ (pos .*?) \]',spec,re.M)
assert len(rows)==10
for i,(pat,row) in enumerate(rows):
    assert pat.count('suc')==i and list(map(int,re.findall(r'pos (\d+)',row)))==[int(j==i) for j in range(10)]
cases=[s.split(' = ') for s in spec.splitlines() if s.startswith('expected (pos ') and 'Some' in s]
assert len(cases)==10 and all(a.count('suc')==b.count('suc')==i for i,(a,b) in enumerate(cases))
assert 'expected (negsuc _) = None' in spec and 'expected (pos _) = None' in spec
print('PASS: frozen hashes, guards, writes, ordered reads, ten one-hot rows, error cases, safety-only diff')

