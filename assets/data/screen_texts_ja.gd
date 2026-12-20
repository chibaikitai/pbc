class_name ScreenTextsJa
extends RefCounted
## The Japanese table of ScreenTexts (assets/data/screen_texts.gd): same keys, same [kw]...[/kw]
## tags. A message key or a field missing here falls back to the English text. Look and layout
## fields (title_color, title_size, prompt_key ...) stay in the English table.

const MESSAGES: Dictionary = {
	&"mission1_intro": {
		"label": "ミッション1-1",
		"title": "家に帰る",
		"body": "あなたは、東京の小さなアパート(601号室、6階)で暮らしています。\n家へ帰る途中です。",
		"goal": "[kw]自宅へ[/kw]向かおう(601号室、6階)。",
	},
	&"mission1_2_intro": {
		"label": "ミッション1-2",
		"title": "地震に備える",
		"body": "家に着きました。\n部屋の中で[kw]防災グッズ[/kw]を探しましょう。\n[kw]非常用持ち出し袋[/kw]を準備しましょう。",
		"goal": "[kw]非常用持ち出し袋[/kw]を詰めよう。",
	},
	&"mission2_intro": {
		"label": "ミッション2",
		"title": "建物から避難する",
		"body": "建物の近くで[kw]火事[/kw]が起きました。\nここにいるのは危険です。\n出る準備をして、建物から出る[kw]安全な道[/kw]を探しましょう。\n[kw]二次災害[/kw]のもとになるものを、置いて行かないでください。",
		"goal": "建物の外へ[kw]出よう[/kw]。",
	},
	&"mission3_intro": {
		"label": "ミッション3",
		"title": "避難所へ避難する",
		"body": "建物の外に出ました。\n[kw]避難の標識[/kw]に従って、さくら小学校の体育館へ向かいましょう。\n[kw]塀[/kw]や[kw]電線[/kw]から離れて、安全に気をつけて。",
		"goal": "[kw]小学校の体育館[/kw]へ行こう。",
	},
	&"elevator_trap": {
		"title": "ゲームオーバー",
		"heading": "エレベーターに閉じ込められた!",
		"body": "揺れで、[kw]エレベーター[/kw]が階の途中で止まりました。\nドアは開きません。",
	},
	&"mission_prevent_breaker": {
		"label": "ミッション2+",
		"title": "漏電を防ぐ",
	},
	&"mission_prevent_gas": {
		"label": "ミッション2+",
		"title": "ガス漏れを防ぐ",
	},
	&"mission_prevent_both": {
		"label": "ミッション2+",
		"title": "漏電とガス漏れを防ぐ",
	},
	&"mission_no_elevator": {
		"label": "ミッション",
		"title": "エレベーターを使わずに脱出する",
	},
	&"quake_avoided": {
		"title": "よくできました",
		"body": "けがはしていないようです。",
	},
	&"quake_hit": {
		"title": "頭のけが",
		"body": "机の下で身を守りませんでした。\n[kw]頭に何かが落ちてきました[/kw]。ふらふらして、動きがゆっくりになります。",
	},
}

const PROFILE: Dictionary = {
	"title": "プロフィール",
	"about_heading": "あなたについて",
	"about": "あなたは、東京でひとり暮らしをしている留学生です。\nエレベーターと階段のある建物の、6階のアパートに住んでいます。",
	"mission_heading": "いまのミッション",
	"area_heading": "避難先",
	"area": "避難先は、まだ発表されていません。\n情報に注意してください。",
}

const PROFILE_MISSIONS: Dictionary = {
	&"PREP": "ミッション1:準備する\n部屋の中で[kw]防災グッズ[/kw]を探して、[kw]非常用持ち出し袋[/kw]を準備しよう。",
	&"QUAKE": "身を守る\n揺れが止まるまで、[kw]身を守ろう[/kw]。",
	&"MITIGATION": "ミッション2:建物から避難する\n部屋を出る準備をして、建物から出る[kw]安全な道[/kw]を探そう。",
	&"EVACUATION": "ミッション2:建物から避難する\n[kw]玄関のドア[/kw]から部屋を出よう。",
}

const PROFILE_LEAK_MISSIONS: Dictionary = {
	&"ELEVATOR": "ミッション2:エレベーターを使わずに脱出する\n[kw]エレベーター[/kw]が階の途中で止まりました。建物から出る[kw]ほかの道[/kw]を探そう。",
	&"BREAKER": "ミッション2+:漏電を防ぐ\n出かけたあと、部屋が[kw]火事[/kw]になりました。二度と起こさないようにしましょう。",
	&"GAS": "ミッション2+:ガス漏れを防ぐ\n出かけたあと、部屋が[kw]火事[/kw]になりました。二度と起こさないようにしましょう。",
	&"BOTH": "ミッション2+:漏電とガス漏れを防ぐ\n出かけたあと、部屋が[kw]火事[/kw]になりました。二度と起こさないようにしましょう。",
}

const GUIDE_TITLE: String = "遊び方"
const GUIDE_MOUSE_NOTE: String = "マウスで見回すには、ゲームの画面を一度クリックしてください。"
