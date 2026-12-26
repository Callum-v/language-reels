from PIL import Image,ImageDraw,ImageFont
S=1024; im=Image.new("RGB",(S,S),(229,57,53)); d=ImageDraw.Draw(im)
f=ImageFont.truetype("/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc",720,index=2)
b=d.textbbox((0,0),"中",font=f); w,h=b[2]-b[0],b[3]-b[1]
d.text(((S-w)/2-b[0]-40,(S-h)/2-b[1]-30),"中",font=f,fill="white")
cx,cy,r=790,790,130; d.ellipse((cx-r,cy-r,cx+r,cy+r),fill="white")
d.polygon([(cx-45,cy-70),(cx-45,cy+70),(cx+75,cy)],fill=(229,57,53))
im.save("/mnt/project-files/chinese-app/ChineseReels/ChineseReels/Assets.xcassets/AppIcon.appiconset/icon.png")
