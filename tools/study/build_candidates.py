import sqlite3,json,sys
c=sqlite3.connect(sys.argv[1])
rows=c.execute('select simplified,pinyin,gloss,hsk,freq_rank from entries where hsk<=4 and freq_rank is not null order by freq_rank').fetchall()
seen={};w={1:1,2:1.2,3:1.8,4:3}
for s,p,g,h,f in rows:
    if s in seen: continue
    seen[s]=(s,p,g,h,f,f*w[h])
# also primary non-hsk check of polyphones handled by curators
lst=sorted(seen.values(),key=lambda x:x[5])[:1000]
out=[{"rank":i+1,"hanzi":s,"pinyin":p,"gloss":g,"hsk":h,"freq":f} for i,(s,p,g,h,f,_) in enumerate(lst)]
json.dump(out,open(sys.argv[2],'w'),ensure_ascii=False,indent=0)
print(len(out)); print([x['hanzi'] for x in out[:120]])
