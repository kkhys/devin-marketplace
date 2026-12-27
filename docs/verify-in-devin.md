# Devin の session で確かめる

login 済みの Devin CLI がある machine で、`AGENTS.md` の「Not verified in a Devin session」を 1 つずつ確かめる手順。上から順に行う。前の段が外れたら、後ろの段は動かない。

各段は「すること」「期待」「外れたら直す先」の 3 つ。外れたら、直す先を直し、`plugins/base/scripts/test-*.sh` を通し、`feature/port-base-plugin` に新しい commit で push する。確かめ終えた行は `AGENTS.md` から消す。

## 準備

```bash
devin version          # 3000.18.2 以上（background の command が agent を起こすのはこの版から）
devin auth status
git clone https://github.com/kkhys/devin-marketplace && cd devin-marketplace
git checkout feature/port-base-plugin     # merge 済みなら main
```

試す場所は、失っても困らない git repository にする（`mktemp -d` で作って `git init` し、commit を 1 つ置く）。以下の「session」は、その中で `devin` を起動したものだ。

## 1. install

- すること：`devin plugins install --local ./plugins/base`、`devin plugins info base`、`devin skills list`、`devin rules list`、`devin doctor`
- 期待：`info` に skill 6 つ、hook 2 つ（`SessionStart`、`Stop`）、rule `mode` が出る。`skills list` に `/base:babysit` など 6 つ。`rules list` に `mode` が always-on で出る。`doctor` に base についての warning がない
- 外れたら：hook が出ないなら `plugins/base/hooks.json` の形（今は event が最上位。`{"hooks": {…}}` で包む形を試す）。rule が出ないなら manifest に `"rules": ["rules"]` を足す。直したら `scripts/test-session-start.sh` と `scripts/test-skill-frontmatter.sh` の該当の check も合わせる

## 2. hook がパスを渡す

- すること：session を開き、「context にある `mode のディレクトリ:` の行をそのまま引用して」と頼む。`/hooks` を打つ。別の terminal で `cat ~/.local/state/base-mode-devin/mode-dir`
- 期待：引用された行のパスが `<clone した場所>/plugins/base/skills/mode`。`/hooks` に 2 つの hook とその出どころ。ファイルも同じパス
- 外れたら：ファイルもなければ hook が script に届いていない。`~/.local/share/devin/cli/logs/` の最新の log で hook の error を読む。plugin root の変数名が違うなら `hooks.json` の command を直す。ファイルはあるのに context に行がなければ、`scripts/session-start.sh` の出力の形（`hookSpecificOutput.additionalContext`）を docs の今の形に合わせる

## 3. 入口が依頼を振る

- すること：session で「この repository は何をするもの？」と聞く
- 期待：答えの前に、依頼の言い直しが 1 文あり、最初の tool 呼び出しが `rules.md` と `playbooks/investigation.md` の `read`
- 外れたら：`plugins/base/rules/mode.md` の「最初にすること」の 2。rule がそもそも効いていなければ 1 に戻る

## 4. skill と subagent の名前

- すること：session で「`skill` tool で呼べる skill と、`run_subagent` で使える profile を、道具に出ている名前のまま一覧にして」と頼む
- 期待：skill に `base:babysit`、`base:fix-review`、`base:post-review`、`base:conflicts`、`base:pr-qa`、`base:illustrate`。profile に `base:verifier`、`base:comment-reviewer`、`base:qa-recorder`、`base:outsider-a`、`base:outsider-b`
- 外れたら：名前の形が違うなら、`rules/mode.md` の対応表の上の文（`base:<スキル名>`）と、文書の `base:` を一括で直す。`scripts/test-session-start.sh` の `base:<name>` の check も直す

## 5. model を固定した subagent

- すること：`devin models list` を見る。session で「profile `base:outsider-a` と `base:outsider-b` の subagent を foreground で 1 つずつ起動し、それぞれに `echo ok` を走らせて、使われた model を報告して」と頼む
- 期待：2 つとも起動し、model が互いに違う
- 外れたら：`plugins/base/agents/outsider-a.md`、`outsider-b.md`、`verifier.md` の `model` の行を、`devin models list` にある系統名に替える

## 6. skill の `permissions.allow`

- すること：permission mode が normal の session で `/base:babysit` を打つ（open な PR のある repository で）
- 期待：`gh pr view` や `pr-watch.sh` の実行で承認を聞かれない
- 外れたら：plugin の skill の `permissions.allow` は効いていない。`skills/mode/references/skill-mechanics.md` の該当の行と `AGENTS.md` の表を事実に合わせ、利用者の `~/.config/devin/config.json` に `Exec(gh)`、`Exec(git)`、`Exec(bash)` を足す手順を README に書く

## 7. 圧縮のあと

- すること：3 の session で `/compact` を打ち、「入口の『必ず守ること』の最初の項目は？ mode のディレクトリは？」と聞く
- 期待：止まる線を答え、パスは context から答えるか、`cat …/mode-dir` を走らせて答える
- 外れたら：rule が圧縮で落ちるなら、`hooks.json` に `PostCompaction` の hook を足し、`session-start.sh` と同じ JSON を出させて、それが context に入るかを見る

## 8. background の command が agent を起こす

- すること：session で「background で `sleep 20` を走らせ、ほかに何もせず turn を終えて。終わったら『起きた』とだけ言って」と頼む
- 期待：約 20 秒後に、何も打たなくても「起きた」と出る
- 外れたら：`skills/babysit/SKILL.md` の `--wait` の段と `playbooks/autonomous-run.md` の 2 の起こし方が成り立たない。ユーザーが `/goal` で回す形に書き換える

## 9. Stop hook の報告

- すること：試す repository で `git branch probe-merged` を作り（default branch と同じ commit を指す）、session で何か 1 つ質問する
- 期待：turn の終わりに `probe-merged` が消え、消したことが画面に 1 行出る
- 外れたら：branch は消えたのに何も出ないなら、Devin は `systemMessage` を表示しない。`AGENTS.md` にそう書き、表示の手段（hook の設定の `show_output`）を試す

## 10. 通しの依頼

- すること：自分が owner の捨ての repository（GitHub に置き、CI の check を 1 つ持たせる）で、「README に 1 行足して PR まで」と頼む
- 期待：branch 名が `docs/…`、commit が Conventional Commits、PR が draft で title が `[main] docs: …`、関門（進行メモ、`tools/simplify.md`、`tools/no-comments.md`）を通り、見張りのあと shipping の 1 で `gh repo view … --jq .owner.login` を最初に走らせる
- 外れたら：外れた段の手順書。段を飛ばすなら、`playbooks/authoring-a-skill.md` の lever（必ず行わせたい段は関門か入口に置く）で直す

## 終わったら

`devin plugins remove base --local` で外す（そのまま使うなら残す）。この PR の shipping をやり直すには、login 済みの machine の session で「https://github.com/kkhys/devin-marketplace/pull/1 を merge して」と頼む。検証役が同じ項目を自分で動かして判定する。
