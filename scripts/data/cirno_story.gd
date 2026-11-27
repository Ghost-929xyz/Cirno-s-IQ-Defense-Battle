extends RefCounted

const OPENING := [
	{"speaker": "前情提要", "text": "雾之湖忽然下起了怪雪。一群不知从哪冒出来的小冰人爬上岸，开始拆琪露诺的家。"},
	{"speaker": "琪露诺", "text": "咦？湖里怎么冒出来这么多小冰人？", "portrait": "res://assets/portraits/cirno/normal/cirno_11_speaking.png"},
	{"speaker": "琪露诺", "text": "喂！那是咱的家！不许拆！", "portrait": "res://assets/portraits/cirno/teary/cirno_10_teary_surprised.png"},
	{"speaker": "琪露诺", "text": "不听咱的话……好啊，咱自己捏几个！", "portrait": "res://assets/portraits/cirno/smug/cirno_03_smug.png"},
	{"speaker": "琪露诺", "text": "好了！你们几个，去把它们赶走！", "portrait": "res://assets/portraits/cirno/normal/cirno_01_smile.png"},
]
const WAVES := [
	"来了！别让它们靠近咱家！",
	"怎么又来一群？刚才那群是来探路的？",
	"不许往家里跑！咱在这边呢！",
	"停一下！咱还没捏……算了，边捏边打！",
	"咱数数还剩几个……你们别乱跑啊！",
	"这群打完，咱倒要看看你们从哪儿冒出来的！",
]
const CLEANUP := [
	{"speaker": "琪露诺", "text": "还有冰人往外冒……湖那边是不是有个冰堡？", "portrait": "res://assets/portraits/cirno/normal/cirno_02_neutral.png"},
	{"speaker": "琪露诺", "text": "等等，咱想起来了！那是咱以前堆的！", "portrait": "res://assets/portraits/cirno/awkward/cirno_05_sweat.png"},
	{"speaker": "琪露诺", "text": "一直泡在魔力泉里，居然开始自己捏兵了啊。", "portrait": "res://assets/portraits/cirno/normal/cirno_11_speaking.png"},
	{"speaker": "琪露诺", "text": "咱堆的冰堡，还想跟咱比捏兵？走，把它拆啦！", "portrait": "res://assets/portraits/cirno/smug/cirno_03_smug.png"},
]
const VICTORY := [
	{"speaker": "琪露诺", "text": "赢啦！咱把咱自己堆的冰堡打败啦！", "portrait": "res://assets/portraits/cirno/normal/cirno_01_smile.png"},
	{"speaker": "琪露诺", "text": "那这算咱赢了两次，还是输了一次……", "portrait": "res://assets/portraits/cirno/awkward/cirno_05_sweat.png"},
	{"speaker": "琪露诺", "text": "算了，都算咱赢！", "portrait": "res://assets/portraits/cirno/smug/cirno_04_eyes_closed_smile.png"},
]
const DEFEAT := [
	{"speaker": "琪露诺", "text": "咱家呢？！刚才还那么大一个呢！", "portrait": "res://assets/portraits/cirno/teary/cirno_07_crying.png"},
]
const NEXT_BATTLE := [
	{"speaker": "琪露诺", "text": "怎么又有小冰人？", "portrait": "res://assets/portraits/cirno/normal/cirno_11_speaking.png"},
	{"speaker": "琪露诺", "text": "咱以前好像……还堆过一座。嗯，就一座！", "portrait": "res://assets/portraits/cirno/awkward/cirno_05_sweat.png"},
]
const EPISODES := {
	"opening": {"pages": OPENING, "title": "雾之湖 · 冰霜异变", "continue": "开始远征"},
	"cleanup": {"pages": CLEANUP, "title": "雾之湖 · 冰堡的来历", "continue": "继续清剿"},
	"victory": {"pages": VICTORY, "title": "雾之湖 · 战后", "continue": "进入结算"},
	"defeat": {"pages": DEFEAT, "title": "雾之湖 · 咱家呢", "continue": "进入结算"},
	"next_battle": {"pages": NEXT_BATTLE, "title": "雾之湖 · 又一座冰堡", "continue": "继续部署"},
}
