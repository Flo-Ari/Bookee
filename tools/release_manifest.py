#!/usr/bin/env python3
import argparse, hashlib, json, re
from pathlib import Path
p=argparse.ArgumentParser()
p.add_argument('--tag',required=True);p.add_argument('--apk',type=Path,required=True);p.add_argument('--out',type=Path,required=True)
a=p.parse_args()
root=Path(__file__).resolve().parents[1]
v=re.search(r'^version:\s*([0-9.]+)\+(\d+)',(root/'pubspec.yaml').read_text(),re.M)
assert v,'Expected semver+build number in pubspec.yaml'
version,code=v.groups()
assert re.fullmatch(r'v\d+\.\d+\.\d+(?:[-.][\w.-]+)?',a.tag)
assert a.tag=='v'+version or a.tag.startswith('v'+version+'-'),'Tag must match pubspec.yaml version'
def checksum(algorithm):
    with a.apk.open('rb') as f: return hashlib.file_digest(f,algorithm).hexdigest()
manifest={'tag':a.tag,'version':version,'versionCode':int(code),'asset':a.apk.name,'size':a.apk.stat().st_size,
          'sha1':checksum('sha1'),'sha256':checksum('sha256'),'notes':'查看 GitHub Release 的版本说明。'}
a.out.write_text(json.dumps(manifest,ensure_ascii=False,indent=2),encoding='utf-8')
print(json.dumps(manifest,ensure_ascii=False))
