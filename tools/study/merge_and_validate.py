import json,sys,re,unicodedata
ws=[]
for i in (1,2,3): ws+=json.load(open(f'out/words{i}.json'))
ranks=[w['rank'] for w in ws]; assert ranks==list(range(1,1001)),"ranks"
hz=[w['hanzi'] for w in ws]; print("dups",len(hz)-len(set(hz)))
keys={"rank","hanzi","pinyin","english","pos","hsk","example"}
bad=[w['rank'] for w in ws if set(w)!=keys or not all(w['example'].get(k) for k in('hanzi','pinyin','english'))]
print("badkeys",bad[:10])
# pinyin without tone marks (neutral-only words fine), with digits or spaces
print("pinyin w/ space/digit",[ (w['hanzi'],w['pinyin']) for w in ws if re.search(r'[\d ]',w['pinyin'])][:20])
print("example missing word",sum(1 for w in ws if w['hanzi'] not in w['example']['hanzi']))
print([ (w['hanzi'],w['pinyin']) for w in ws if w['hanzi'] in '没了得一不地着重数还行长都'])
json.dump({"version":1,"words":ws},open('words.json','w'),ensure_ascii=False,indent=1)
g=json.load(open('out/grammar.json'))
roles={"subject","verb","object","time","place","measure","negation","particle","adjective","adverb","question","connector","other"}
for L in g['lessons']:
    for e in L['examples']:
        s="".join(p['text'] for p in e['parts'])
        assert all(p['role'] in roles for p in e['parts'])
    for q in L['quiz']: assert 0<=q['answer']<len(q['choices'])
print("lessons",len(g['lessons']),[L['id'] for L in g['lessons']])
print("answer dist",[sum(1 for L in g['lessons'] for q in L['quiz'] if q['answer']==i) for i in range(4)])
