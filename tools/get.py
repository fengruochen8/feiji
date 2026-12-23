import requests,pathlib,sys,concurrent.futures as futures,hashlib,zipfile,time,struct,io,os
from pathlib import Path
prefix="https://github.com/godotengine/godot-builds/releases/download/4.5.1-stable/"
ed="Godot_v4.5.1-stable_win64.exe.zip"
tp="Godot_v4.5.1-stable_export_templates.tpz"
def direct(filename):
 r=requests.head(prefix+filename,allow_redirects=True,timeout=20)
 r.raise_for_status()
 return (r.url,int(r.headers['Content-Length']))
def chunk(meta,a,b):
 url,size=meta
 for i in range(6):
  try:
   with requests.get(url,headers={'Range':'bytes=%d-%d'%(a,b-1)},timeout=(10,16),stream=True) as r:
    if r.status_code==206 and r.headers['Content-Range'].startswith('bytes %d-'%a):
     data=r.content
     if len(data)==b-a:return data
  except Exception as e: print(a,type(e).__name__,flush=True)
  time.sleep(.5+i)
 raise RuntimeError(a)
def down(name,meta,a,b):
 part=1024*1024*2
 def write(o):
  path=Path('parts')/(name+str(o))
  if not path.exists() or path.stat().st_size!=min(part,b-o):path.write_bytes(chunk(meta,o,min(b,o+part)))
  print(o,flush=True)
  return path
 Path('parts').mkdir(exist_ok=True)
 with futures.ThreadPoolExecutor(7) as pool:return b''.join(p.read_bytes() for p in pool.map(write,range(a,b,part)))
def editor():
 meta=direct(ed)
 dat=down('ed',meta,0,meta[1])
 sums=requests.get(prefix+'SHA512-SUMS.txt',timeout=30).text
 sha=hashlib.sha512(dat).hexdigest()
 assert any(line.startswith(sha) and line.endswith(ed) for line in sums.splitlines()),sha
 print('verified',sha)
 Path('editor.zip').write_bytes(dat)
 with zipfile.ZipFile(io.BytesIO(dat)) as z:z.extractall('engine')
def template():
 import zlib,binascii
 meta=direct(tp);size=meta[1]
 tail=chunk(meta,size-65536,size)
 i=tail.find(b'templates/android_release.apk')
 i=tail.rfind(b'PK\x01\x02',0,i)
 method,=struct.unpack_from('<H',tail,i+10)
 crc,compressed,length=struct.unpack_from('<III',tail,i+16)
 off,=struct.unpack_from('<I',tail,i+42)
 assert 1e7<compressed<2e8 and length==102152390 and method==8
 data=down('a',meta,off,off+compressed+512)
 n,x=struct.unpack_from('<HH',data,26)
 raw=zlib.decompress(data[30+n+x:30+n+x+compressed],-15)
 assert len(raw)==length and binascii.crc32(raw)==crc
 with zipfile.ZipFile(io.BytesIO(raw)) as z:assert not z.testzip()
 Path('release_template.apk').write_bytes(raw)
 print('APK template',hashlib.sha256(raw).hexdigest())
if __name__=='__main__':
 for target in sys.argv[1:]:{'ed':editor,'apk':template}[target]()
