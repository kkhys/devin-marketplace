# Skill mechanics

`playbooks/authoring-a-skill.md` の 1 が指す、Devin に固有の事実。書く文書が skill、rule、agent のときに何が変わるかを扱う。出どころは https://docs.devin.ai/cli/extensibility/skills/creating-skills 、https://docs.devin.ai/cli/extensibility/rules 、https://docs.devin.ai/cli/subagents 、https://docs.devin.ai/cli/extensibility/plugins/overview で、食い違ったら docs に合わせる。「実機」と書いた行は、docs になく、Devin CLI v3000.18.13 で見たことだ。

## Invocation

選択肢は 2 つで、2 種類の load を引き換えにする。frontmatter の `triggers`（既定は `[user, model]`）で決まる。

- model-invoked な skill は `triggers` に `model` を持つ。agent が自分の判断で起動でき、ほかの skill からも届き、名前を打って呼ぶこともできる。`description` は skill の最上位の context pointer で、session の始めに全 skill の分が一覧として載る。見つけてもらえる代わりに、context load を払い続ける。Mechanics：`triggers` を書かず、model 向けの `description` に trigger の枝まで書く（`when_to_use` という key はない。`playbooks/authoring-a-skill.md` の pointer の lever がそのまま当てはまる）。
- user-invoked な skill は、`triggers: [user]` で description を agent の手の届かないところへ外す。invoke できるのは名前を打つ人間だけだ。context load はゼロだが、cognitive load を使う。その skill があることを覚えておく index はあなた自身だ。Mechanics：`description` は人間向けの 1 行の要約にして、trigger の一覧を外す。
- 3 つ目の `triggers: [model]` は、skill を model から届くままにして `/` の補完から外す。ユーザーの操作として意味を持たない背景知識に使う。

model-invocation を選ぶのは、agent が自力でその skill に届く必要があるときか、ほかの skill が届く必要があるときだけ。手で起動するだけなら user-invoked にして、context load を払わない。

2 つの user-invoked な skill がどちらも必要とする reference は、どちらにも置けない。互いに相手を起動できないからだ。skill の仕組みの外にある普通のファイルへ出す。どの skill からも指せる外部の reference になる。

## Invocation による分割

model-invoked な skill を切り出すのは、単独で trigger になるべきはっきりした leading word があるとき（実際に自分の prompt で使っている trigger word のこと）か、ほかの skill がそこへ届く必要があるときだ。常に読み込まれる description が 1 つ増える分の context load を払うので、単独で届くことにそれだけの価値が要る。

## Router skill

user-invoked な skill が覚えきれないほど増えたら、積み上がった cognitive load は router skill で解消する。ほかの skill の名前と、それぞれをいつ使うかを並べた user-invoked な skill 1 つだ。人間は多数の代わりに 1 つだけ覚えればよい。router はヒントを出せるだけで、起動はできない。

## rule と hook

- 必ず context に要るものは always-on rule に置く（plugin では `rules/*.md` に `trigger: always_on`）。毎 session、CLI、Desktop、cloud のどこでも入る。1 つの rule は先頭から 64 KiB まで（CLI は 32 KiB という記述が changelog にある）。常に払う context load なので、本文より厳しく削る。
- hook の `additionalContext` は、動く値（パス、件数）を渡すのに使い、決まりを運ばせない。`SessionStart` が走るのは開始と resume だけで、圧縮のあとは走らない。cloud の session では background で走り、context は次の turn から届く。plugin の hook は fail open で、落ちても session は続く。
- hook の `command` は shell の文字列だ。plugin の hook には plugin root が環境変数で渡る（`DEVIN_PLUGIN_ROOT`、`CLAUDE_PLUGIN_ROOT`、`PLUGIN_ROOT`）。project の場所は `DEVIN_PROJECT_DIR`。

## frontmatter の効き方

- skill の key は `name`、`description`、`argument-hint`、`model`、`subagent`、`agent`、`allowed-tools`、`permissions`、`triggers`。
- `allowed-tools` は制限ではない。skill が呼ばれているあいだ、確認なしで使える道具の事前承認だ。値は Devin の tool 名（`read`、`edit`、`write`、`grep`、`glob`、`exec`、`mcp__<server>__<tool>`）。`exec` と書くと、すべての command を承認する。
- command の範囲は `permissions.allow` に `Exec(gh pr view)` の形で書く。語の単位の前方一致で、glob ではない。禁じるのは `permissions.deny`。
- Claude Code の形（`Bash(gh pr view:*)`）は、error にならずに黙って落ちる。実機：`Read` は `read` として残り、`Bash(...)` は消えた。
- `model` が要る役目は、skill ではなく agent 定義に書く。
- agent の key は `name`、`description`、`model`、`allowed-tools`（別名 `tools`）、`max-nesting`。agent の `allowed-tools` は本当の制限で、載っていない道具は使えない。`ask_user_question` は subagent に渡らない。
- agent の `maxTurns`、`effort`、`isolation`、`skills` は無視される。実機：`devin doctor` が `unsupported frontmatter keys ignored` と警告する。worktree の隔離と skill の読み込みは、agent の本文に手順として書く。
- plugin の agent は plugin root の `agents/` からだけ読まれ、`<plugin>:<name>` の profile になる。読まれるのは local の session（CLI、Desktop）だけで、cloud の session にはない。
- `run_subagent` が取るのは profile で、model は選べない。親と違う model で書かせるには、`model` を固定した agent 定義が要る。subagent は親の会話を引き継がない。background の subagent は、承認済みでない道具を拒否される。

## 置き換え

skill の本文で置き換えられるのは `$ARGUMENTS` と `$1` から `$9` だけだ（`$0` は残る。placeholder がなければ、引数は本文の末尾に足される）。skill のディレクトリを指す変数も、`` !`cmd` `` の実行結果の差し込みもない。実機：Claude Code の `CLAUDE_SKILL_DIR` の置き換えを書いた skill は、`devin skills show` でその文字のまま出る。だから、skill も、`read` で読ませる文書（手順書、道具、原則）も、パスを mode のディレクトリから書き、要る command を本文に書いて agent に走らせる。
