# ゲーム内テキスト(日本語版)

`docs/content/` にある英語版を、日本語にしたものです。**下訳(AI翻訳)なので、自然な日本語への訂正待ちです。**
コードは含みません。画面を作るときは、中央のテキスト(`assets/data/game_text_ja.gd` など)へ、
同じキーで写します。

英語版が元です。意味を変えたいときは、先に英語版を直してください。

| ファイル | 画面(issue) | キーの例 |
|---|---|---|
| [missions.md](missions.md) | 03 ミッション1の紹介 (#4)、13 ミッション2の紹介 (#14) | `mission1_intro`, `mission2_intro` |
| [profile.md](profile.md) | 05 プロフィール (#6) | `profile_*` |
| [safety_check.md](safety_check.md) | 10 安全確認 (#11) | `safety_check` |
| [smartphone_alert.md](smartphone_alert.md) | 11 スマホの警報 (#12) | `phone_alert` |
| [fire_announcement.md](fire_announcement.md) | 12 近くの火事に気づく (#13) | `screen.fire_notice` |
| [home_fire.md](home_fire.md) | 自宅の火事とタイムスリップ(建物を出たあと) | `screen.home_fire.*`, `mission_prevent_*` |
| [item_feedback.md](item_feedback.md) | 07 準備の結果 (#8) | `item_feedback.<item_id>` |
| [education_review.md](education_review.md) | 20 最終結果とふり返り (#21) | `review_*` |
| [learn_more.md](learn_more.md) | 20 「くわしく」 (#21) | `learn_*` |
| [elevator_trap.md](elevator_trap.md) | 18 エレベーターに閉じ込められる / ゲームオーバー (#19) | `elevator_trap` |
| [emergency_stairs.md](emergency_stairs.md) | 19 階段での避難 (#20) | `prompt.stairs.*` |
| [past_earthquakes.md](past_earthquakes.md) | 過去の地震 | |

## 書き方のルール(英語版より)

- **短く、やさしい文**:留学生にも伝わるように、1文に1つの内容、よく使う言葉、現在形、プレイヤーは「あなた」。
  慣用句は避ける。日本語の用語は、初めて出るときに説明する(例:*震度*)。
- **シナリオが知っていることだけを書く。** プレイヤーが確信できないとき(例:揺れが止まった直後)は、
  「〜ようだ」「〜かもしれない」を使う。
- **アイテムの優先順位は、画面04と06では見せない。** `item_feedback.md` の理由は、
  詰めたあと(画面07)と、ふり返り(画面20)でだけ見せる。
- **公的な情報で事実を確認し**、各ファイルの末尾に出典を書く。
  **[SOURCE NEEDED]** の行は、まだ公的なページで確認できていない。
- シナリオの地名(公園、学校)は**架空**。

> 日本語版のメモ:日本語のゲームでは、英語版にある「留学生向けの説明」(例:震度とは何か)は、
> そのまま残していますが、日本で暮らす人には不要な場合があります。訂正のときに、必要かどうか見てください。
