from fontTools.ttLib import TTFont
from fontTools import subset
from fontTools.varLib import instancer
from pathlib import Path
p=Path(__file__).resolve().parents[1]/'game'
chars=set(''.join(f.read_text(encoding='utf8') for f in p.rglob('*.gd'))+''.join(chr(i) for i in range(32,127)))
f=TTFont('C:/Windows/Fonts/NotoSansSC-VF.ttf')
o=subset.Options()
o.name_IDs=[0,1,2,3,4,5,6,13,14]
q=subset.Subsetter(options=o);q.populate(text=''.join(chars));q.subset(f)
f=instancer.instantiateVariableFont(f,{'wght':700},inplace=True)
f.save(p/'ui/pilot.ttf')
