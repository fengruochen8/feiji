import requests,zipfile,io,re,hashlib,pathlib,time,shutil
name='Godot_v4.5.1-stable_export_templates.tpz'
url="https://github.com/godotengine/godot-builds/releases/download/4.5.1-stable/"+name
s=requests.Session()
class Remote(io.RawIOBase):
 def __init__(self):
  h=s.head(url,allow_redirects=True,timeout=25)
  h.raise_for_status()
  self.url=h.url
  self.size=int(h.headers['Content-Length'])
  self.off=0
  self.cache={}
 def seek(self,o,whence=0):
  self.off=[0,self.off,self.size][whence]+o
  return self.off
 def tell(self):return self.off
 def seekable(self):return True
 def read(self,n=-1):
  if n<0:n=self.size-self.off
  if n==0:return b''
  a=self.off;b=min(a+n,self.size)
  while True:
   k=a//(1024*1024*6)
   if k not in self.cache:
    lo=k*1024*1024*6;hi=min(lo+1024*1024*6,self.size)-1
    print(lo,hi,flush=True)
    for j in range(3):
     try:
      with s.get(self.url,headers={'Range':f'bytes={lo}-{hi}'},timeout=60,stream=True) as r:
       if r.status_code!=206 or r.headers.get("Content-Range","").split("/")[0]!=f'bytes {lo}-{hi}': raise RuntimeError((r.status_code,str(r.headers.get("Content-Range"))))
       self.cache[k]=r.content
       break
     except Exception as err:
      if j==2: raise RuntimeError(type(err).__name__) from None
      time.sleep(1)
   offset=a%(1024*1024*6)
   piece=self.cache[k][offset:offset+(b-a)]
   if not piece: raise EOFError
   self.off+=len(piece)
   return piece if self.off==b else piece+self.read(b-self.off)
with zipfile.ZipFile(Remote()) as z:
 for fn in z.namelist():
  if fn.endswith('web_nothreads_release.zip') or fn.endswith('/web_release.zip'):
   print(fn,z.getinfo(fn).file_size,flush=True)
   if fn.endswith('web_nothreads_release.zip'):
    data=z.read(fn)
    with zipfile.ZipFile(io.BytesIO(data)) as web:
     assert web.testzip() is None
     print(web.namelist())
    pathlib.Path('tools/web_nothreads_release.zip').write_bytes(data)
    print(fn,hashlib.sha256(data).hexdigest(),flush=True)
