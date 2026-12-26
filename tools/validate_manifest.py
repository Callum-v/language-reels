import json,sys,re
m=json.load(open(sys.argv[1])); assert m["version"]==1
ids=set(); errs=[]
for c in m["clips"]:
    assert re.fullmatch(r"[a-z0-9-]+",c["id"]) and c["id"] not in ids; ids.add(c["id"])
    for k in ("title","duration","segments"): assert k in c,(c["id"],k)
    prev=-1
    for s in c["segments"]:
        for k in ("start","end","text","english","words"): assert k in s,(c["id"],k)
        assert prev<=s["start"]<s["end"]<=c["duration"]+0.01,(c["id"],s["text"]); prev=s["end"]
        assert "".join(w["hanzi"] for w in s["words"])==s["text"],("tokens!=text",s["text"])
        for w in s["words"]:
            if w.get("punct"): continue
            assert w.get("pinyin") and w.get("english"),w
            assert not re.search(r"\d",w["pinyin"]),w
            if "start" in w: assert s["start"]<=w["start"]<w["end"]<=s["end"],w
print("OK",len(m["clips"]),"clips")
