"""Dev tool: joins screenshots into one contact sheet. sheet.py out.png in1.png in2.png ..."""
import sys
from PIL import Image
ims=[Image.open(p).convert("RGB").resize((800,450)) for p in sys.argv[2:]]
W=Image.new("RGB",(1600,450*((len(ims)+1)//2)))
for i,m in enumerate(ims): W.paste(m,(800*(i%2),450*(i//2)))
W.save(sys.argv[1])
