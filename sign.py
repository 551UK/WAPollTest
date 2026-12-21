# Minimal ad-hoc SHA-256 signature for this locally built arm64 dylib.
import struct as s, hashlib, pathlib
f=pathlib.Path('WATextCompat.dylib')
b=bytearray(f.read_bytes())
def u(i):return s.unpack_from('<I',b,i)[0]
p=32
assert u(0)==0xfeedfacf and u(12)==6
for _ in range(u(16)):
 k=u(p)
 assert k!=29
 if k==25:
  off=u(p+40)
  if b[p+8:p+18]==b'__LINKEDIT':link=p
  else:
   if not off:assert u(p+72+48)>=32+u(20)+16
   s.pack_into('<Q',b,p+32,16384)
   s.pack_into('<Q',b,p+48,16384)
 p+=u(p+4)
assert b[p:p+16]==bytes(16)
b+=bytes(-len(b)%16)
n=len(b);pages=(n+4095)//4096
ident=b'uk.551.watextcompat\0'
ho=88+len(ident)
size=ho+pages*32
s.pack_into('<IIII',b,p,29,16,n,20+size)
s.pack_into('<II',b,16,u(16)+1,u(20)+16)
s.pack_into('<Q',b,link+48,n+20+size-u(link+40))
cd=s.pack('>9I4B4I4Q',0xfade0c02,size,0x20400,2,ho,88,0,pages,n,32,2,0,12,0,0,0,0,0,0,16384,0)+ident
assert len(cd)==ho
cd+=b''.join(hashlib.sha256(b[i:i+4096]).digest() for i in range(0,n,4096))
b+=s.pack('>5I',0xfade0cc0,20+size,1,0,20)+cd
assert len(b)==n+20+size
f.write_bytes(b)
