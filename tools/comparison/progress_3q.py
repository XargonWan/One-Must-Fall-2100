"""Progress sheet for true-3D HARs (local only, contains originals):
    uv run -q --no-project --with pillow python tools/comparison/progress_3q.py <har> <id> <out.png>
Row 1: MECHLAB 0/36/90 deg (colour channels) | turntable render; row 2: fight idle/punch/kick | render_pose3d.
Each trio: sprite | model | overlay (model under the 55% sprite)."""
import sys
from PIL import Image, ImageDraw
har,hid,out=sys.argv[1],sys.argv[2],sys.argv[3]
H=260
def fit(im,h=H,res=Image.LANCZOS):
    return im.resize((max(1,im.width*h//im.height),h),res)
def trio(sp,md,lab):
    sp=fit(sp,H,Image.NEAREST); md=md.resize(sp.size,Image.LANCZOS)
    ov=Image.new("RGBA",sp.size,(25,25,35,255)); ov.alpha_composite(md); s2=sp.copy(); s2.putalpha(s2.getchannel("A").point(lambda a:a*55//100)); ov.alpha_composite(s2)
    return [sp,md,ov],lab
rows=[]
r=[]
for k,lab in ((0,"0"),(2,"36"),(5,"90")):
    a=Image.open(f"reference/local/turntable/{har}/c{k:02d}.png").convert("RGBA"); a=a.crop(a.getbbox())
    b=Image.open(f"build/{har}/tt/t{k:02d}.png").convert("RGBA"); b=b.crop(b.getbbox())
    r.append(trio(a,b,f"MECHLAB {lab} deg"))
rows.append(r); r=[]
for m,f,lab in ((11,0,"idle"),(42,2,"punch"),(41,2,"kick")):
    a=Image.open(f"reference/local/hars/{hid}/channels/m{m:02d}_f{f:02d}.png").convert("RGBA")
    b=Image.open(f"build/{har}/p3d_m{m}_f{f}.png").convert("RGBA")
    r.append(trio(a,b,f"fight {lab} (yawed)"))
rows.append(r)
W=max(sum(sum(i.width+4 for i in t)+16 for t,_ in row) for row in rows)
o=Image.new("RGB",(W,len(rows)*(H+30)),(25,25,35)); d=ImageDraw.Draw(o)
for y,row in enumerate(rows):
    x=0
    for t,lab in row:
        d.text((x,y*(H+30)+2),lab+": sprite | model | overlay",fill=(255,255,0))
        for im in t: o.paste(im,(x,y*(H+30)+18),im); x+=im.width+4
        x+=16
if o.width>1600: o=o.resize((1600,o.height*1600//o.width),Image.LANCZOS)
o.save(out); print(o.size)
