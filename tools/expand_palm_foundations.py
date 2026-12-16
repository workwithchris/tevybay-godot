"""Compile district-surveyed footings without lifting buildings or touching protected lots."""
import json
from pathlib import Path
import sys
import check_city_lots as city

raw, bound_file, packed_file, dst, report_file=map(Path,sys.argv[1:6])
region=sys.argv[6] if len(sys.argv)>6 else "palm"
def in_region(x,z):
    if region=="palm":return -735<x<-515 and 120<z<325
    if region=="ridge":return (270<x<500 and -770<z<-420) or (-245<x<105 and -1330<z<-1050)
    if region=="lighthouse":return 660<x<1000 and -40<z<410
    if region=="saltwick":return -375<x<-119 and 296<z<525
    if region=="ironhaven":return 99<x<359 and 349<z<553
    raise ValueError(f"Unknown review region {region}")
city.raw=raw
city.bounds=json.loads(bound_file.read_text())
packed=json.loads(packed_file.read_text())
done={id for tile in packed.values() for id in tile}
report={"kept":[],"deferred":[]}
for f in sorted(raw.glob("*.json")):
    for p in json.loads(f.read_text())["props"]:
        key,asset,x,y,z,yaw,collision,walk_in,kind,foundation=p
        if not in_region(x,z) or not isinstance(foundation,dict):continue
        if key in done:continue
        if walk_in or collision!="box" or kind!="buildings" or any(landmark in asset for landmark in ("church","castle-keep","lighthouse")):
            report["deferred"].append([key,"protected building or nonstandard footprint"])
            continue
        try:
            lot=city.plan(p,{"pad_only":True})
        except RuntimeError as e:
            report["deferred"].append([key,str(e)])
        else:
            assert lot[:9]==p[:9]
            packed.setdefault(f.stem,{})[key]=lot
            report["kept"].append([key,f.stem,lot[9]["depth"]])
dst.write_text(json.dumps(packed,indent=2)+"\n")
report_file.write_text(json.dumps(report,indent=2)+"\n")
print("FOUNDATION SURVEY",region,len(report["kept"]),"safe,",len(report["deferred"]),"deferred")
print("REVIEW",report["deferred"])
