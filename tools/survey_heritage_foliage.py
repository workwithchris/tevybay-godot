import json,math,re,sys
from pathlib import Path
import check_city_lots as city
city.raw=Path(sys.argv[1])
source=Path(sys.argv[2]).read_text()
key=source.index('const planted=')
reference=[tuple(map(float,p)) for p in re.findall(r'\[(-?[\d.]+),(-?[\d.]+),(-?[\d.]+)\]',source[key:source.index(';',key)])]
regions={}
def altitude(x,z):
    points=city.surface(x,z)
    return max((y for y,m in points if m!=4),default=None)
def plant(model,u,v,k,i):
    x,z=874-v,-470.5+u
    fig='fig' in model
    ground=altitude(x,z)
    if ground is None or ground<.6:return
    if fig:
        samples=[ground]
        for r in [2,5,8,10.9]:
            for angle in range(0,360,45):
                t=math.radians(angle)
                value=altitude(x+math.cos(t)*r*k,z+math.sin(t)*r*k)
                if value is None or value<.45:return
                samples.append(value)
        if max(samples)-min(samples)>.53:return
        ground=min(samples)-.04
    tag=f'{math.floor(x/100)}_{math.floor(z/100)}'
    regions.setdefault(tag,[]).append(dict(path='res://assets/heritage/tevy-'+model+'.glb',p=[x,ground,z],k=k,yaw=i*1.23,solid=fig))
for i,(u,v,k) in enumerate(reference):
    plant('precinct-fig' if i in [15,17] else 'precinct-fig-distance',u,v,k,i)
# Layer smaller original Tevy assets only into the outside gardens, not the court.
for i,(u,v) in enumerate([(-191,100),(-174,92),(-164,122),(-153,115),(-108,107),(-70,113),(-41,123),(-22,119),(13,122),(22,110),(72,108),(93,74),(114,60),(131,31),(110,-55),(81,-68),(32,-80),(-4,-80),(-62,-74),(-106,-63),(-130,-65),(-160,-55),(-186,-16),(-202,42)]):
    plant('bamboo-clump-lod2',u,v,.82+(i%4)*.09,i)
    plant('tree-fern-lod2',u+1.8,v+2.3,.78+(i%3)*.10,i+37)
    plant('split-leaf-monstera-lod1',u-1.7,v-2.0,.74+(i%4)*.10,i+73)
Path('data/heritage-foliage-sectors.json').write_text(json.dumps(regions,separators=(',',':'))+'\n')
print('BASANTAPUR TEVY FOLIAGE',sum(len(v) for v in regions.values()),'including',sum(p['solid'] for v in regions.values() for p in v),'terrain-seated figs')
