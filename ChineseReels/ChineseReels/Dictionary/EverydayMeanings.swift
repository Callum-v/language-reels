import Foundation

/// What very common words usually mean in everyday speech. CC-CEDICT lists meanings by history, so its first one is
/// often rare: 没 "drowned", 只 "grain that has begun to ripen". Each line is word|reading|meaning; the reading is
/// CC-CEDICT's numbered pinyin and picks the entry. tools/word-split-check fails if a line matches no entry.
enum EverydayMeanings {
    static let usual = table("""
        在|zai4|at; in; on; to be (somewhere)
        就|jiu4|then; just; right away
        想|xiang3|to want to; to think; to miss (sb)
        个|ge4|(measure word); individual
        没|mei2|not; haven't; there isn't
        只|zhi3|only; just
        别|bie2|don't; other; to leave
        被|bei4|by (sb); quilt
        把|ba3|(marks what is acted on); to hold
        让|rang4|to let; to make (sb do sth); to yield
        太|tai4|too; very; extremely
        里|li3|in; inside
        跟|gen1|with; and; to follow; heel
        下|xia4|down; below; next
        次|ci4|time (once, twice); next
        干|gan4|to do; to work; trunk
        话|hua4|words; speech; language
        才|cai2|only; only then; just now; talent
        叫|jiao4|to be called; to call; to shout
        带|dai4|to bring; to take along; belt
        打|da3|to hit; to play (a sport); to make (a call)
        年|nian2|year
        回|hui2|to go back; to return; time
        钱|qian2|money; coin
        行|xing2|OK; all right; to go
        一直|yi1 zhi2|always; all along; straight
        时|shi2|when; time; hour
        过|guo4|to pass; to celebrate; (have done before)
        正|zheng4|just now; right (in the middle of); upright
        棒|bang4|great; excellent; stick
        老|lao3|old; always
        位|wei4|(measure word for people); place
        掉|diao4|to fall; to drop; away
        种|zhong3|kind; type; seed
        家伙|jia1 huo5|guy; fellow; tool
        月|yue4|month; moon
        号|hao4|number; day of the month; size
        张|zhang1|(measure word for flat things); to open
        条|tiao2|(measure word for long things); strip
        件|jian4|(measure word for clothes, matters); item
        刚|gang1|just now; only just; hard
        本|ben3|(measure word for books); this; root
        份|fen4|portion; share; copy
        块|kuai4|piece; yuan (money); lump
        周|zhou1|week; circle
        杯|bei1|cup; glass
        点|dian3|a little; o'clock; point; to order (food)
        开|kai1|to open; to drive; to turn on
        像|xiang4|to be like; to look like
        国人|guo2 ren2|person of a country; compatriots
        一个人|yi1 ge4 ren2|one person; alone
        一次|yi1 ci4|once; one time
        一下|yi1 xia4|a little; briefly; for a moment
        一般|yi1 ban1|usually; ordinary; so-so
        挣|zheng4|to earn (money); to struggle free
        剪|jian3|to cut (with scissors)
        课|ke4|class; lesson; course
        题|ti2|question; problem; topic
        米|mi3|meter; rice
        帅|shuai4|handsome; commander
        双|shuang1|pair; two; double
        同学|tong2 xue2|classmate; fellow student
        加油|jia1 you2|come on!; keep going!; to refuel
        不好意思|bu4 hao3 yi4 si5|excuse me; sorry; embarrassed
        第|di4|(turns 1, 2, 3 into 1st, 2nd, 3rd)
        祝|zhu4|to wish (sb well)
        喔|o1|oh; I see
        重|zhong4|heavy; serious
        空|kong1|empty; air; sky
        背|bei4|back (of the body); to learn by heart
        倒|dao4|to pour; upside down; however
        处|chu4|place; spot
        发|fa1|to send; to give out
        装|zhuang1|to pretend; to install; to pack
        语|yu3|language; speech
        坏了|huai4 le5|broken; gone bad; oh, no!
        作文|zuo4 wen2|essay; to write an essay
        特别|te4 bie2|especially; special; unusual
        拼音|pin1 yin1|pinyin (Chinese in Latin letters)
        酒店|jiu3 dian4|hotel; bar
        裤|ku4|trousers; pants
        节|jie2|festival; section; joint
        句|ju4|sentence; phrase
        岁|sui4|years old; year (of age)
        宝贝|bao3 bei4|darling; baby; treasure
        不过|bu4 guo4|but; however; only
        还是|hai2 shi5|or; still; had better
        站|zhan4|to stand; station
        哪|na3|which; how
        么|me5|(ending of 什么, 怎么)
        相|xiang1|each other; one another
        请|qing3|please; to ask; to invite; to treat
        谢谢|xie4 xie5|thank you; thanks; to thank
        读|du2|to read; to read aloud; to study
        比|bi3|than; compared with; to compare
        跑|pao3|to run; to run away
        挂|gua4|to hang; to hang up (the phone)
        饭|fan4|meal; food; cooked rice
        大陆|da4 lu4|mainland (China); continent
        爷爷|ye2 ye5|grandpa (father's father)
        完了|wan2 le5|finished; over; done for
        粉丝|fen3 si1|fans; followers; bean vermicelli
        不想|bu4 xiang3|to not want to; unexpectedly
        不会|bu4 hui4|cannot; will not; unlikely
        意思|yi4 si5|meaning; idea
        准备|zhun3 bei4|to prepare; to get ready; to plan to
        电|dian4|electric; electricity; lightning
        没事儿|mei2 shi4 r5|it's nothing; no problem; to be free
        生活|sheng1 huo2|life; to live
        日|ri4|day; sun
        过去|guo4 qu4|to pass; to go over; the past
        """)

    /// Straight after a number or 几, 每, 这, 那, 哪: "three of them", "eight o'clock".
    static let counted = table("""
        只|zhi1|(measure word for animals)
        家|jia1|(measure word for shops, companies)
        把|ba3|(measure word for things you hold)
        口|kou3|(measure word for family members)
        头|tou2|(measure word for farm animals)
        天|tian1|day; days
        """)
    /// Only after a number: 这点 is "this little bit".
    static let onTheClock = table("点|dian3|o'clock; point")

    private static func table(_ text: String) -> [String: (reading: String, meaning: String)] {
        Dictionary(uniqueKeysWithValues: text.split(separator: "\n").map { line in
            let parts = line.split(separator: "|").map(String.init)
            return (parts[0], (parts[1], parts[2]))
        })
    }
}
