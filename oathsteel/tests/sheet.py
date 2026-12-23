import sys,glob
from PIL import Image
out,cols,scale=sys.argv[1],int(sys.argv[2]),float(sys.argv[3])
files=sys.argv[4:]
ims=[Image.open(f).convert("RGB") for f in files]
w,h=ims[0].size; w2,h2=int(w*scale),int(h*scale)
rows=(len(ims)+cols-1)//cols
s=Image.new("RGB",(cols*(w2+8)-8,rows*(h2+8)-8),(255,0,255))
for i,m in enumerate(ims): s.paste(m.resize((w2,h2),Image.LANCZOS),((i%cols)*(w2+8),(i//cols)*(h2+8)))
s.save(out)
