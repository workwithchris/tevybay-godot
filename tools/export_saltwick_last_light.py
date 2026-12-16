"""Copy the original Saltwick route into the native world's coordinate system."""
import json, math, re, sys
from pathlib import Path
source=Path(sys.argv[1]).read_text()
def smooth(a,b,x):
    t=max(0,min(1,(x-a)/(b-a)))
    return t*t*(3-2*t)
def point(x,z):
    assert z>=698
    dx=(56*math.sin((z-455)*.012)-19*math.sin((z-455)*.027))*smooth(492,572,z)
    width=39*math.sin((z-503)*.015)*smooth(490,599,z)
    px=x+dx*(1+.29*math.sin(x*.0105))+width*math.tanh(x/365)
    pz=z+(36*math.sin(px*.0158)+24*math.cos((px-30)*.023))*smooth(445,698,z)
    return [round(px+60,3),round(pz-400,3)]
def route(name):
    start=source.index('export const '+name+'=')
    return [point(float(x),max(698,float(z))) for x,z in re.findall(r'\[(-?\d+(?:\.\d+)?),(-?\d+(?:\.\d+)?)\]',source[start:source.index('] as const;',start)])]
out,back=route('SALTWICK_LAST_OUT'),route('SALTWICK_LAST_RETURN')
# First board is just inland of the dock ramp; keep it on the surveyed dry pad.
data={'stops':[out[1],out[6],out[-1]],'out':out[1:15]+[[-251,460],[-262,459],[-273,455],[-278,445],[-278,438]]+out[15:],'back':back[:-1]}
# Rebuild the missing civil-work deck where the terrain exporter retained the cut.
# The neighboring baked roadway is about 2.90 m here. Leave the lower passage open.
data['deck']=[]
for a,b,kind in [(-281.2,-279.75,'verge'),(-279.75,-270.2,'road'),(-270.2,-268.8,'verge')]:
    q=[point(a,765.9),point(b,765.9),point(a,771.7),point(b,771.7)]
    data['deck'].append({'kind':kind,'corners':q,'top':2.905,'depth':.29})
Path('data/saltwick-last-light-native.json').write_text(json.dumps(data,indent=2)+'\n')
print(data['stops'])
