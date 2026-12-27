# Run

app を起動して動かし、変更が本物の上で働くのを見る。test が通ることとは別の確認だ。パスはどれも mode のディレクトリから。

1. その repository の動かし方を探す。この順で、最初に見つかったものを使う。
   - session のスキル一覧にある、その repository の検証のスキル（`verify-<app>`）。`skill` tool で呼ぶ。
   - その repository の AGENTS.md か CLAUDE.md にある起動と確認の方法。
   - README、package の scripts、Makefile、`mise.toml` などの task。
2. 見つからなければ、種類に合わせて動かす。

   | 種類 | 動かし方 |
   | --- | --- |
   | CLI、script | 実際の引数で command を打ち、出力と exit code を見る |
   | server、API | background で起動し、ready になるのを待ち、`curl` で呼ぶ。終わったら止める |
   | browser の app | 起動して URL を開く。画面の操作が要る確認は `base:qa-recorder` の役目だ |
   | library | 公開の API を呼ぶ短い script を、一時ディレクトリに書いて走らせる |

3. 変えた流れを 1 回通す。変える前と比べられるなら、同じ操作を base でも行う。
4. 自分が始めた process は、その id で止める。ほかの process は止めない。

起動できなかった、動かせなかったときは、「確認できなかった」と理由を書き、通ったことにしない。確かめ方を手探りで見つけたら、報告の最後で `playbooks/create-verification-skill.md` を提案する。

報告：使った動かし方、打った command と実際の出力（長ければ最後の 40 行）、見えた振る舞い。
