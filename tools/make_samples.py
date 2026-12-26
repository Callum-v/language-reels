import json, subprocess, os, sys
OUT="/mnt/project-files/chinese-app/ChineseReels/ChineseReels/Resources"
os.makedirs(OUT+"/Clips", exist_ok=True)
P=lambda h: {"hanzi":h,"punct":True}
def W(h,p,e,hsk=1):
    d={"hanzi":h,"pinyin":p,"english":e}
    if hsk: d["hsk"]=hsk
    return d
nihao=W("你好","nǐ hǎo","hello; hi")
wo=W("我","wǒ","I; me"); ni=W("你","nǐ","you"); hao=W("好","hǎo","good; well")
xie=W("谢谢","xièxie","thanks; thank you"); hen=W("很","hěn","very")
bei=W("杯","bēi","cup; glass (measure word)")
CLIPS=[
 dict(id="sample-01",title="Saying hello",titleZh="打招呼",level=1,colors=("0xE53935","0x8E24AA"),segs=[
  ("你好！","nǐ hǎo!","Hello!",[nihao,P("！")]),
  ("你好吗？","nǐ hǎo ma?","How are you?",[ni,hao,W("吗","ma","(question particle)"),P("？")]),
  ("我很好，谢谢。","wǒ hěn hǎo, xièxie.","I'm fine, thanks.",[wo,hen,hao,P("，"),xie,P("。")]),
  ("再见！","zàijiàn!","Goodbye!",[W("再见","zàijiàn","goodbye; see you"),P("！")]),
 ]),
 dict(id="sample-02",title="Ordering coffee",titleZh="点咖啡",level=1,colors=("0x6D4C41","0xFF8F00"),segs=[
  ("你好，我要一杯咖啡。","nǐ hǎo, wǒ yào yì bēi kāfēi.","Hi, I'd like a cup of coffee.",[nihao,P("，"),wo,W("要","yào","to want; would like",2),W("一","yì","one"),bei,W("咖啡","kāfēi","coffee",2),P("。")]),
  ("大杯还是小杯？","dà bēi háishi xiǎo bēi?","Large or small?",[W("大","dà","big; large"),bei,W("还是","háishi","or (in questions)",3),W("小","xiǎo","small; little"),bei,P("？")]),
  ("大杯，谢谢。","dà bēi, xièxie.","Large, thanks.",[W("大","dà","big; large"),bei,P("，"),xie,P("。")]),
  ("一共二十块。","yígòng èrshí kuài.","That's twenty yuan in total.",[W("一共","yígòng","altogether; in total",3),W("二十","èrshí","twenty"),W("块","kuài","yuan (money, spoken)"),P("。")]),
 ]),
 dict(id="sample-03",title="Counting to ten",titleZh="数字",level=1,colors=("0x1E88E5","0x00ACC1"),segs=[
  ("一、二、三、四、五。","yī, èr, sān, sì, wǔ.","One, two, three, four, five.",[W("一","yī","one"),P("、"),W("二","èr","two"),P("、"),W("三","sān","three"),P("、"),W("四","sì","four"),P("、"),W("五","wǔ","five"),P("。")]),
  ("六、七、八、九、十。","liù, qī, bā, jiǔ, shí.","Six, seven, eight, nine, ten.",[W("六","liù","six"),P("、"),W("七","qī","seven"),P("、"),W("八","bā","eight"),P("、"),W("九","jiǔ","nine"),P("、"),W("十","shí","ten"),P("。")]),
  ("我有三个朋友。","wǒ yǒu sān gè péngyou.","I have three friends.",[wo,W("有","yǒu","to have; there is"),W("三","sān","three"),W("个","gè","(general measure word)"),W("朋友","péngyou","friend"),P("。")]),
 ]),
 dict(id="sample-04",title="Introducing yourself",titleZh="自我介绍",level=1,colors=("0x43A047","0x00897B"),segs=[
  ("你好，我叫小明。","nǐ hǎo, wǒ jiào Xiǎo Míng.","Hi, my name is Xiao Ming.",[nihao,P("，"),wo,W("叫","jiào","to be called; to call"),W("小明","Xiǎo Míng","Xiao Ming (a name)",None),P("。")]),
  ("我是中国人。","wǒ shì Zhōngguórén.","I'm Chinese.",[wo,W("是","shì","to be; is"),W("中国人","Zhōngguórén","Chinese person"),P("。")]),
  ("你叫什么名字？","nǐ jiào shénme míngzi?","What's your name?",[ni,W("叫","jiào","to be called; to call"),W("什么","shénme","what"),W("名字","míngzi","name"),P("？")]),
  ("认识你很高兴。","rènshi nǐ hěn gāoxìng.","Nice to meet you.",[W("认识","rènshi","to know; to meet"),ni,hen,W("高兴","gāoxìng","happy; glad"),P("。")]),
 ]),
 dict(id="sample-05",title="Thank you & sorry",titleZh="谢谢和对不起",level=1,colors=("0xF4511E","0xFDD835"),segs=[
  ("谢谢你！","xièxie nǐ!","Thank you!",[xie,ni,P("！")]),
  ("不客气。","bú kèqi.","You're welcome.",[W("不","bú","not; no"),W("客气","kèqi","polite; courteous"),P("。")]),
  ("对不起！","duìbuqǐ!","Sorry!",[W("对不起","duìbuqǐ","sorry; excuse me"),P("！")]),
  ("没关系。","méi guānxi.","It's okay; never mind.",[W("没关系","méi guānxi","it doesn't matter; no problem"),P("。")]),
 ]),
]
def dur(f): return float(subprocess.check_output(["ffprobe","-v","error","-show_entries","format=duration","-of","csv=p=0",f]))
def run(*a): subprocess.run(a,check=True,capture_output=True)
SR=22050; GAP=0.7; LEAD=0.5
tmp="/tmp/gen/w"; os.makedirs(tmp,exist_ok=True)
manifest={"version":1,"clips":[]}
for c in CLIPS:
    parts=[]; t=LEAD; segs=[]
    run("ffmpeg","-y","-f","lavfi","-i",f"anullsrc=r={SR}:cl=mono","-t",str(LEAD),f"{tmp}/lead.wav")
    run("ffmpeg","-y","-f","lavfi","-i",f"anullsrc=r={SR}:cl=mono","-t",str(GAP),f"{tmp}/gap.wav")
    parts.append(f"{tmp}/lead.wav")
    for i,(text,py,en,words) in enumerate(c["segs"]):
        f=f"{tmp}/{c['id']}_{i}.wav"
        run("espeak-ng","-v","cmn","-s","120","-w",f+".raw.wav",text)
        run("ffmpeg","-y","-i",f+".raw.wav","-ar",str(SR),"-ac","1",f)
        d=dur(f); start=t; end=t+d
        # proportional word timing across non-punct chars (skip ~8% head/tail silence)
        lex=[w for w in words if not w.get("punct")]
        n=sum(len(w["hanzi"]) for w in lex)
        a=start+d*0.06; b=end-d*0.08; cur=a; ws=[]
        for w in words:
            w=dict(w)
            if not w.get("punct"):
                L=(b-a)*len(w["hanzi"])/n
                w["start"]=round(cur,2); w["end"]=round(cur+L,2); cur+=L
            ws.append(w)
        segs.append({"start":round(start,2),"end":round(end,2),"text":text,"pinyin":py,"english":en,"words":ws})
        parts += [f, f"{tmp}/gap.wav"]; t=end+GAP
    total=t+0.3
    with open(f"{tmp}/list.txt","w") as fh: fh.write("".join(f"file '{p}'\n" for p in parts))
    run("ffmpeg","-y","-f","concat","-safe","0","-i",f"{tmp}/list.txt","-ar","44100",f"{tmp}/{c['id']}.wav")
    c1,c2=c["colors"]
    vf=(f"drawtext=fontfile=/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc:text='{c['titleZh']}':fontsize=120:fontcolor=white:x=(w-tw)/2:y=h*0.22:shadowcolor=black@0.4:shadowx=4:shadowy=4,"
        f"drawtext=fontfile=/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc:text='{c['title']}':fontsize=54:fontcolor=white@0.9:x=(w-tw)/2:y=h*0.22+170")
    out=f"{OUT}/Clips/{c['id']}.mp4"
    run("ffmpeg","-y","-f","lavfi","-i",f"gradients=s=720x1280:c0={c1}:c1={c2}:x0=0:y0=0:x1=720:y1=1280:speed=0.01:r=24",
        "-i",f"{tmp}/{c['id']}.wav","-vf",vf,"-t",f"{total:.2f}","-c:v","libx264","-preset","slow","-crf","30","-pix_fmt","yuv420p",
        "-profile:v","main","-c:a","aac","-b:a","64k","-ac","1","-movflags","+faststart","-shortest",out)
    manifest["clips"].append({"id":c["id"],"title":c["title"],"titleZh":c["titleZh"],"level":c["level"],"duration":round(dur(out),2),
        "video":{"file":c["id"]+".mp4"},"source":{"name":"Generated sample (espeak-ng TTS)","license":"CC0"},"segments":segs})
    print(c["id"],round(total,1),os.path.getsize(out)//1024,"KB")
json.dump(manifest,open(OUT+"/manifest.json","w"),ensure_ascii=False,indent=2)
