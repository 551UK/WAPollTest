from pathlib import Path
import subprocess,tempfile,struct,hashlib
src=Path('TextCompat.m').read_text()
part=src[src.index('enum { MaxPollBytes'):src.index('static Bool ordinary')]
part+=src[src.index('static Bool matches'):src.index('static id question')]
with tempfile.TemporaryDirectory() as d:
 exe=d+'/test'
 subprocess.run(['cc','-x','c','-','-o',exe],input='typedef _Bool Bool;\n'+part+'''
#include <assert.h>
int main(void) {
 for(int flags=0;flags<32;flags++) for(unsigned n=0;n<=1026;n++)
   assert(eligible(flags&1,(flags&2)!=0,(flags&4)!=0,(flags&8)!=0,(flags&16)!=0,n)
      == (flags==9 && n>0 && n<=1024));
 for(int bits=0;bits<8;bits++) for(int n=0;n<4;n++)
  for(int selected=0;selected<3;selected++) for(unsigned bytes=0;bytes<=1026;bytes++)
   assert(matches(bits&1,selected,n,bits&2,bits&4,bytes)==
          ((bits==3 || bits==5 || bits==7) && n==2 && selected==1 && bytes>=1 && bytes<=1024));
 return 0;
}''',text=True,check=True)
 subprocess.run([exe],check=True)
b=Path('WATextCompat.dylib').read_bytes()
def u(i):return struct.unpack_from('<I',b,i)[0]
p=32
assert u(4)==0x100000c and u(12)==6
verified=False
for i in range(u(16)):
 if u(p)==29:
  n=u(p+8);cd=b[n+20:];get=lambda k:struct.unpack_from('>I',cd,k)[0]
  assert get(32)==n and get(4)==len(cd)
  assert cd[get(16):]==b''.join(hashlib.sha256(b[:n][j:j+4096]).digest() for j in range(0,n,4096))
  verified=True
 p+=u(p+4)
assert verified
assert b'/var/jb' not in b
for name,pre,arch in [('rootful','','iphoneos-arm')]:
 deb='WAPollTest_0.0.5_'+name+'.deb'
 for field,value in [('Architecture',arch),('Author','551.UK'),('Name','WAPollTest (Rootful)'),('Version','0.0.5')]:
  assert subprocess.check_output(['dpkg-deb','-f',deb,field],text=True).strip()==value
 with tempfile.TemporaryDirectory() as d:
  subprocess.run(['dpkg-deb','-x','WAPollTest_0.0.5_'+name+'.deb',d],check=True)
  assert (Path(d)/pre/'Library/MobileSubstrate/DynamicLibraries/WATextCompat.dylib').read_bytes()==b
  assert 'net.whatsapp.WhatsApp' in (Path(d)/pre/'Library/MobileSubstrate/DynamicLibraries/WATextCompat.plist').read_text()
  assert len([f for f in Path(d).rglob('*') if f.is_file()])==2
print('Routing cases, signature hashes and rootful package passed')

for selector in [b'sendPollCreationMessageWithName:',b'createSlices:',b'isFromMe',b'WAMessageAttributedTextSlice',b'WATextMessageSlicer']:
 assert selector in b
for selector in [b'addPollType:',b'setUniqueIdentifier:',b'Test 8',b'Test 7']:
 assert selector not in b
print('Sender and UI references present, network experiments absent')

import unicodedata
a,b=chr(0x2800),chr(0x2800)*2
for form in ('NFC','NFD','NFKC','NFKD'):
 assert unicodedata.normalize(form,a).strip()==a and unicodedata.normalize(form,b).strip()==b and a!=b
assert b.encode('utf-16le') in Path('WATextCompat.dylib').read_bytes()
print('Distinct blank option labels verified')
b=Path("WATextCompat.dylib").read_bytes()
assert b'LBHookMessage' in b and b'/usr/lib/libhooker.dylib' in b
for item in [b'_method_setImplementation',b'NSHomeDirectory',b'Run Test',b'Share Log',b'UIApplicationDidBecomeActiveNotification',b'WAPollTest-',b'UIButton',b'writeToFile:']:
 assert item not in b
p=32
versions=[]
for i in range(u(16)):
 if u(p)==50:versions.append((u(p+8),u(p+12)))
 if u(p)==25:
  for j in range(u(p+64)):
   q=p+72+j*80
   assert u(p+24)<=u(q+32) and u(q+32)+u(q+40)<=u(p+24)+u(p+32)
 p+=u(p+4)
assert versions==[(2,0xc0000)]
print('iOS 12.0 target, libhooker lookup, segment bounds and absence of diagnostics verified')
from bindings import check
check('WATextCompat.dylib')
assert 'firmware (>= 12.0)' in subprocess.check_output(['dpkg-deb','-f',deb,'Depends'],text=True)
assert b'MSHookMessageEx' in b and b'blackColor' in b
assert b'_objc_alloc_init' not in b
print('Firmware metadata and fallback symbols verified')

image=Path('WATextCompat.dylib').read_bytes()
for key in ('CFBundleShortVersionString','CFBundleVersion','25.1.80','686433971','objectForInfoDictionaryKey:'):
 assert key not in src and key.encode() not in image
assert b'net.whatsapp.WhatsApp' in image and b'_ivar_getTypeEncoding' in image
assert src.index('MethodRef target=checked') < src.index('installDisplay();')
assert 'checked(pollClass' in src and 'class_getInstanceVariable(sender,names[i])' in src
assert '25.1.80' not in subprocess.check_output(['dpkg-deb','-f',deb,'Description'],text=True)
print('Version gates absent, Messenger scope and runtime checks retained')

assert src.count('lengthOfBytesUsingEncoding:4]') == 2
assert '1,024 UTF-8 bytes' in subprocess.check_output(['dpkg-deb','-f',deb,'Description'],text=True)
for sample in ['a'*1024,'é'*512,'😀'*256,'a'*1020+'😀']:
 assert len(sample.encode('utf-8'))==1024 and len((sample+'a').encode('utf-8'))==1025
print('Verified 1024-byte send and display limit, metadata and UTF-8 samples')
