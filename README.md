# Java Servlet サンプル集

JSP / Servlet / Bootstrap 4 で作る Web システムのサンプル集です。
Web でよくある画面や機能を「実際に動く状態」で 1 つずつ置き、ブラウザで動作を確認しながら
そのままソースコードを読めるようにしたサイトです。

- **デモ** … 実際に動く画面
- **ソースコード** … その画面を動かしている JSP / Servlet（行番号・コピーボタン付き）
- **解説** … つまずきやすい所のメモ

サンプルにしにくい話（1 台の localhost では再現できないこと、コードではなく判断の話）は
**座学メモ**という読み物として `/topics` にまとめています。

開発環境は Docker（Tomcat 9）、コードは VS Code で開く前提で構成しています。

---

## 1. 動かす

必要なもの: **Docker** のみ（Java や Maven はコンテナの中で使うため、ローカルに無くても動きます）

```bash
git clone https://github.com/yasudaProduct/JavaServletSample.git
cd JavaServletSample

docker compose up --build
```

ブラウザで <http://localhost:8080/> を開きます。

停止は `Ctrl + C`、またはバックグラウンド起動している場合は `docker compose down` です。

```bash
docker compose up -d --build   # バックグラウンドで起動
docker compose logs -f tomcat  # ログを見る
docker compose down            # 停止
```

`make` が使える環境なら `make up` / `make down` / `make logs` でも同じことができます（`make help` で一覧）。

### Docker を使わない場合（Eclipse / Ant）

Docker や Maven を使わず、**Eclipse とそれに同梱されている Ant だけ**でもビルドできます。
依存ライブラリは `lib/` にコミットしてあるためネットワークも不要です。

```bash
ant            # dist/ROOT.war を作る
ant test       # JUnit 5 を実行する
```

Eclipse へは「既存プロジェクトをワークスペースへ」でインポートすれば、
そのまま開きます（設定済みのプロジェクトファイルを同梱しています）。
このリポジトリは **2 プロジェクト構成**なので、**両方チェックしてインポート**してください。

| プロジェクト | 種類 |
| --- | --- |
| `JavaServletSample` | 動的 Web プロジェクト |
| `servlet-sample-shared`（`shared/`） | 共通ライブラリ（Java プロジェクト） |

Maven を使う場合は、共通ライブラリを先に入れる 2 段階になります
（`make build` なら自動で順番に実行します）。

```bash
mvn -f shared/pom.xml install
mvn package
```

**手順は [docs/ECLIPSE.md](docs/ECLIPSE.md)** にまとめてあります。
Maven 側と同じ内容の WAR ができるので、どちらを使っても構いません。

---

## 2. 開発の流れ

| 変更したファイル | 反映のしかた |
| --- | --- |
| JSP（`WEB-INF/views`, `WEB-INF/tags`） | **保存してブラウザを再読み込みするだけ**（数秒で反映） |
| CSS / JavaScript（`assets`） | **保存してブラウザを再読み込みするだけ** |
| Java（`src/main/java`） | `docker compose up -d --build` で再ビルド |

ホスト側のソースをコンテナにマウントしているため、画面まわりの修正は再ビルド無しで確認できます
（マウントの内容は `docker-compose.yml` を参照）。

### VS Code

推奨拡張機能は `.vscode/extensions.json` に入れてあります。VS Code でフォルダを開くと
インストールを促されます（Java 拡張パック、JSP、XML、Docker、EditorConfig）。

- コード補完を効かせたい場合は、ローカルにも **JDK 17 以上** を入れてください（実行自体は Docker 側で行います）
- `Ctrl + Shift + B` で「Docker: 起動（ビルド込み）」タスクが動きます
- **デバッグ**: コンテナは JPDA ポート 8000 を開けた状態で起動しています。
  ブレークポイントを置いて `F5`（`Tomcat にアタッチ (Docker:8000)`）でステップ実行できます

---

## 3. ディレクトリ構成

```
JavaServletSample/
├── docker-compose.yml           起動設定（ポート・マウント）
├── docker/tomcat/               開発用（Maven でビルド → Tomcat 9 に配置）
├── docker/cloudflare/           本番用（Cloudflare Containers 向け）
├── pom.xml                      Maven の設定
├── build.xml                    Ant の設定（Maven を使わないルート）
├── lib/                         Ant / Eclipse 用の依存ライブラリ（provided / runtime / test）
├── shared/                      共通ライブラリ（別プロジェクト。WAR の WEB-INF/lib に同梱される）
├── Makefile                     よく使うコマンド
├── wrangler.jsonc               Cloudflare の設定（デプロイ先）
├── worker/index.ts              Cloudflare Worker（コンテナへの入口）
├── .github/workflows/           GitHub Actions（main への push でデプロイ）
├── docs/                        追加ドキュメント
├── .vscode/                     VS Code の設定・デバッグ構成
├── .settings/ .classpath .project   Eclipse の設定（動的 Web プロジェクト）
└── src/
    ├── main/
    │   ├── java/com/example/servletsample/
    │   │   ├── catalog/         サンプル一覧・座学メモ（目次）の仕組みと定義
    │   │   ├── common/          共通処理（BaseServlet / ソース読み込み / DB 接続）
    │   │   ├── web/             サイト自体の画面（トップ・カテゴリ・検索）
    │   │   ├── web/tag/         独自タグ（ソースコード表示）
    │   │   └── samples/         各サンプルの Servlet
    │   ├── resources/           メッセージの properties（ビルドで WEB-INF/classes へ）
    │   └── webapp/
    │       ├── WEB-INF/
    │       │   ├── views/       画面の JSP（samples/ がサンプル本体、topics/ が座学メモ、error/ がエラーページ）
    │       │   ├── tags/        共通レイアウト（layout / sample / icon …）
    │       │   ├── tlds/        独自タグの定義
    │       │   └── web.xml      アプリ全体の設定
    │       ├── assets/          CSS / JS / Bootstrap（CDN ではなく同梱）
    │       └── META-INF/context.xml
    └── test/java/               テストコード（JUnit 5）※ src/main と同じパッケージ構成
```

### 画面の作り

- JSP はすべて `/WEB-INF/views/` に置き、ブラウザから直接開けないようにしています。
  画面を出すのは Servlet の役割で、Servlet が値を用意して JSP へ forward します。
- 共通のヘッダー・サイドバー・フッターは `WEB-INF/tags/layout.tag` にまとめています。
  各ページは `<t:layout>` で囲むだけで同じ見た目になります。
- サンプルページは `<t:sample>` で囲むと「デモ / ソースコード / 解説」のタブが自動で作られます。
  表示するソースコードは Java の定義（`SampleDefinitions`）から取得します。
- 座学メモは `<t:topic>` で囲みます。デモもソースコードも無いので本文だけを書き、
  見出し・関連サンプル・前後リンクは定義（`TopicDefinitions`）から作られます。

---

## 4. サンプルを追加する

1. `src/main/webapp/WEB-INF/views/samples/{カテゴリ}/{ID}.jsp` を作る
2. `src/main/java/com/example/servletsample/catalog/SampleDefinitions.java` に 1 件追加する
3. （必要なら）`@WebServlet("/samples/{カテゴリ}/{ID}")` で Servlet を作る

Servlet が無いサンプルは `SampleDispatcherServlet` が JSP へ転送するため、**JSP 1 枚と定義 1 行**だけで増やせます。

座学メモ（読み物）を増やす場合も同じ形です。

1. `src/main/webapp/WEB-INF/views/topics/{ID}.jsp` を作る（本文だけ書く）
2. `src/main/java/com/example/servletsample/catalog/TopicDefinitions.java` に 1 件追加する

詳しい手順とテンプレートは **[docs/ADD_SAMPLE.md](docs/ADD_SAMPLE.md)** にあります。

---

## 5. 技術構成

| 項目 | 内容 |
| --- | --- |
| 言語 | Java 17 |
| サーバ | Apache Tomcat 9（Docker） |
| API | Servlet 4.0 / JSP 2.3 / JSTL 1.2（`javax.*` 名前空間） |
| 画面 | Bootstrap 4.6、jQuery 3.7（slim）、highlight.js 11 |
| DB | H2 Database 2.2（組み込み・メモリ上で動作。別途 DB サーバは不要） |
| ログ | Log4j 2.26（設定は `src/main/resources/log4j2.xml`） |
| ビルド | Maven（WAR） |
| テスト | JUnit 5 |

Bootstrap などのフロントエンド資産は `src/main/webapp/assets/vendor/` に同梱しています。
インターネットに繋がらない環境でもそのまま動きます。

> **Tomcat 9（`javax.*`）を選んでいる理由**
> 世の中の JSP / Servlet の解説やコードの多くが `javax.servlet` 前提で書かれており、
> 学習・参照用のサンプル集としては合わせた方が読み替えが不要なためです。
> Tomcat 10 以降（`jakarta.servlet`）へ移行する場合は
> [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md#jakarta-ee-tomcat-10-以降-へ移行する場合) を参照してください。

---

## 6. Maven コマンド

ローカルに JDK / Maven がある場合:

```bash
mvn clean package   # WAR をビルド（target/ROOT.war と target/ROOT/）
mvn test            # テストを流す（約 830 件）
```

ローカルに入れたくない場合は Docker 上の Maven を使えます:

```bash
docker compose run --rm maven -B clean package
docker compose run --rm maven -B test
```

`mvn test` では、入力チェックや金額計算などのロジック、DAO に加えて、
「登録したサンプル・座学メモの JSP とソースが実在するか」「ID が重複していないか」
「座学メモに書いた関連サンプルの ID が実在するか」といったカタログの整合性までを検査します。
Tomcat は起動しないので数十秒で終わります。
追加したら流しておくと、登録漏れにすぐ気付けます。

テストの書き方そのものは、カテゴリ「テスト」のサンプルで解説しています
（計算ロジック / サービス層 / Servlet の 3 段構え）。

```bash
mvn test -Dtest=OrderPricingTest    # 1 クラスだけ流す
```

---

## 7. デプロイ

`main` ブランチに push すると、GitHub Actions が **Cloudflare** へ自動でデプロイします。

Cloudflare の Workers は Java を実行できないため、Tomcat は
**Cloudflare Containers**（コンテナ実行環境）の上でそのまま動かし、
Worker はリクエストを転送する入口として置いています。

```
ブラウザ → Cloudflare Worker → Cloudflare Container（Tomcat 9 + このアプリ）
```

```
push (main)
  ├─ テスト     mvn verify + Worker の型チェック
  └─ デプロイ   Docker イメージをビルドして Cloudflare へ反映
```

初回だけ Cloudflare のプラン加入・API トークン作成・GitHub Secrets の登録が必要です。
**手順と費用の目安は [docs/DEPLOY.md](docs/DEPLOY.md)** にまとめてあります。

---

## 8. 困ったとき

| 症状 | 対処 |
| --- | --- |
| `port is already allocated` | 8080 番が使用中です。`docker-compose.yml` の `ports` を `"8081:8080"` などに変更してください |
| JSP を直しても反映されない | Tomcat は数秒間隔で更新を見ています。数秒待って再読み込み。それでも変わらなければ `docker compose restart tomcat` |
| Java を直しても反映されない | Java はビルドが必要です。`docker compose up -d --build` |
| 画面が真っ白 / 500 エラー | `docker compose logs -f tomcat` にスタックトレースが出ます。Java を変更した直後なら `docker compose up -d --build` で再ビルドしてください（JSP だけ新しく Java が古いと、画面の途中で止まることがあります） |
| 文字化けする | ファイルを UTF-8 で保存しているか確認してください（`.editorconfig` で UTF-8 に統一しています） |

---

## 9. 収録サンプル

| カテゴリ | 内容 |
| --- | --- |
| 基本 | Servlet と JSP の基本的な流れ |
| 画面デザイン | Bootstrap 4 を使った画面の組み立て |
| アクセシビリティ | スマホでの入力、キーボード操作、読み上げへの配慮 |
| フォーム・入力 | 入力・検証・確認画面といった入力まわり |
| 一覧・検索 | 一覧・検索・ページング、マスタの登録・更新・削除 |
| セッション・認証 | ログイン、スコープ、権限チェック |
| ファイル | アップロード、ダウンロード、CSV / PDF 出力 |
| 非同期通信 | Ajax、JSON API との連携 |
| 複数サーバー・共通化 | サーバーを分けたときの共通処理の切り出し方とビルド |
| 応用・その他 | フィルタ、エラー処理、国際化など |
| テスト | JUnit 5 で単体テストを書く（計算・サービス・Servlet） |

現在は以下の 56 件が入っています。サンプルはこれから追加していきます。

| カテゴリ | サンプル | 内容 |
| --- | --- | --- |
| 基本 | **Hello World** | Servlet で値を用意して JSP へ転送する基本の流れ |
| 基本 | **リクエストパラメータの受け取り方** | `getParameter` / `getParameterValues` / `getParameterMap`、null と空文字の違い、チェックボックスの落とし穴 |
| 基本 | **forward と redirect の違い** | 同じ処理を両方で実行し、URL・スコープ・履歴・再読み込みの違いを比較 |
| 基本 | **include と forward** | 同じ部品を forward と include で呼び比べる。forward では呼び出し元が書いた本文が捨てられ、include では戻ってくる。コンテナが置く `javax.servlet.include.*` / `forward.*` の目印まで |
| 基本 | **スコープ** | request / session / application に値を入れて、いつまで残り誰に見えるかを確かめる |
| 基本 | **Servlet のライフサイクルとスレッド** | 1 インスタンスに複数スレッドが入る。同時アクセスでカウンタがずれる様子を体験 |
| 基本 | **URL と Servlet の対応づけ** | 完全一致・前方一致・拡張子一致・既定のどれが選ばれるか。URL を入れると呼ばれる Servlet と `getServletPath` / `getPathInfo` を判定し、実際に叩いて答え合わせできる |
| 基本 | **リクエストとレスポンスの中身を見る** | 届いたリクエスト行とヘッダの一覧。ステータスコードを選んで返し、`setStatus` と `sendError` で本文が変わることを確かめる。`Content-Type` による見え方の違い、ヘッダに入力値を入れるときの注意 |
| 基本 | **文字コードと文字化け** | 化けるのは「文字」ではなくバイト列の読み方。化け方から原因を見分ける表、GET と POST の受け取りの違い、Shift_JIS で組み立てられたリンクからの復元 |
| 基本 | **Cookie の基本** | ブラウザに預けて毎回送り返してもらう。有効期限・Path・`HttpOnly` を切り替えて発行し、`document.cookie` から見えるかどうか、セッション ID の引換券との関係まで |
| 基本 | **Servlet から直接出力する** | `getWriter` と `getOutputStream` の使い分け。バッファに収まるかどうかで、書いたあとにヘッダを足せるか・書き直せるかが変わることを実際に確かめる |
| 基本 | **設定値の渡し方** | `context-param`（アプリ全体）と `init-param`（Servlet 1 つ）の違い。同じクラスを `web.xml` に 2 回登録して設定違いで動かし、設定値を `init()` で確かめる書き方まで |
| 基本 | **EL と JSTL の基本** | 書いた EL とその結果を並べて確認。エスケープあり / なしの違いも比較 |
| 基本 | **JSP の記法** | ディレクティブ・宣言・スクリプトレット・式・アクションが変換後のどこへ行くか。インクルード 2 種類、`jsp:useBean`、コメントがブラウザまで届くかどうか |
| 基本 | **コンテキストパスと相対パス** | 配備先が変わると CSS と画像だけ 404 になる理由。「/ 始まり」「相対」「`${pageContext.request.contextPath}` 付き」が指す先を並べ、末尾スラッシュで基準が変わることまで確かめる |
| 画面デザイン | **Bootstrap 4 の基本パーツ** | グリッド・ボタン・カード・テーブル・フォーム |
| 画面デザイン | **モーダルの出し方 6 パターン** | 確認モーダル、処理後の完了モーダル、画面遷移後のモーダル、確認 → 登録 → 完了 → 遷移、モーダルの入力・検索結果を元画面へ渡す |
| アクセシビリティ | **スマホで開くキーボードを切り替える** | `type` / `inputmode` / `enterkeyhint` で数字キーボードを出す。`type="number"` を業務で使うと値がどう壊れるかを並べて確認 |
| アクセシビリティ | **自動入力（autocomplete）** | 住所・氏名・パスワードを補完させるトークン。`one-time-code`、iOS の自動大文字化・自動修正の止め方 |
| アクセシビリティ | **ラベルの付け方と入力欄のグループ化** | `label for` / `fieldset` / `legend` / `aria-describedby`。`placeholder` をラベル代わりにしない理由、タップできる大きさ |
| アクセシビリティ | **エラーの伝え方** | 画面の先頭にエラー一覧を出し、フォーカスを移して各項目へ飛ばす。`aria-invalid`、色だけに頼らないメッセージ |
| アクセシビリティ | **マウスを使わずに操作する** | Tab の順番、`tabindex` の使い分け、`:focus-visible`、「本文へスキップ」、モーダルのフォーカストラップ |
| アクセシビリティ | **画面の変化を読み上げで知らせる** | `role="status"` と `role="alert"` の使い分け、進捗バーの `aria-valuenow`、`aria-busy` |
| アクセシビリティ | **表を読み上げと相性よく作る** | `caption` / `th scope` / `aria-sort`。横に長い表をキーボードでもスクロールできるようにする |
| アクセシビリティ | **画像とアイコンの代替テキスト** | `alt` の書き分け、アイコンだけのボタンの `aria-label`、`.sr-only` の使いどころ |
| アクセシビリティ | **色・コントラスト・拡大・動き** | コントラスト比の基準と Bootstrap 4 既定色の実測、色だけに頼らない伝え方、`prefers-reduced-motion` |
| アクセシビリティ | **自分の画面をチェックする手順** | キーボードで一周・200% 拡大・色を抜く・Lighthouse / axe・読み上げ。そのまま使えるチェックリスト付き |
| フォーム・入力 | **入力チェック（サーバ側）** | 必須・形式・範囲・相関チェック。エラー表示と入力値の保持 |
| フォーム・入力 | **入力チェック（フォーカスアウト時）** | blur でその場でチェック。JavaScript を通さずに送るとサーバ側で弾かれることも確認できる |
| フォーム・入力 | **入力チェックの種類** | 必須・文字種・桁数・日付の実在・範囲・相関・選択肢・マスタ突き合わせを、休暇申請フォームで種類ごとに確かめる |
| フォーム・入力 | **入力 → 確認 → 完了（3 画面）** | 値の持ち回りを隠し項目とセッションで比較。確定時に検証をやり直す理由、ワンタイムトークンによる二重送信の防止 |
| 一覧・検索 | **検索つき一覧画面** | 絞り込み・並び替え・ページング（SQL の `LIMIT` / `OFFSET`） |
| 一覧・検索 | **マスタメンテナンス** | 一覧を起点に登録・編集・削除。表示は GET・更新は POST、削除の確認、一意性チェックの二段構え、PRG |
| 一覧・検索 | **更新の競合（楽観ロック）** | 2 人が同時に編集すると相手の変更が黙って消える。`version` 列で気付き、差分を並べて選ばせる。1 人でも再現可能 |
| ファイル | **アップロード・ダウンロード・削除** | ファイルを DB の `BLOB` 列に保存し、一覧から取得・削除する |
| ファイル | **CSV ダウンロード** | 「Excel で開いたら文字化け」の正体は BOM。文字コード・改行・エスケープを切り替えて見比べる。日本語ファイル名、CSV インジェクション対策 |
| ファイル | **PDF を画面に表示する** | フォルダに置いた PDF と DB の `BLOB` 列に入れた PDF を Servlet から返す。画面内への埋め込み（`iframe`・`#page=`）・別タブ・ポップアップ（モーダル / `window.open`）の見せ方、`inline` と `attachment` の違い、パストラバーサル対策 |
| 非同期通信 | **非同期通信の基本** | `fetch` で JSON を取得。ローディング表示、404 / 500 / 通信失敗の扱い |
| 非同期通信 | **インクリメンタルサーチ** | 入力のたびに検索。debounce と AbortController で投げすぎ・古い応答を防ぐ |
| 非同期通信 | **Ajax でフォームを送信する** | 画面遷移せずに送信し、項目ごとのエラーを JSON で受け取る。二重送信の防止 |
| 非同期通信 | **処理の進捗をポーリングで取得する** | 1 秒おきに進捗を問い合わせて進捗バーに反映。終了条件と止め方 |
| セッション・認証 | **ログインとログアウト** | セッションに「ログイン済み」の印を置く。パスワードのハッシュ化、ログイン成功時のセッション ID の振り直し、ログアウトを POST で受ける理由 |
| セッション・認証 | **フィルタで未ログインを弾く** | 認証は 401、権限不足は 403 と返し分ける。Ajax にリダイレクトを返してはいけない理由、オープンリダイレクト対策 |
| セッション・認証 | **CSRF 対策** | 罠のページから送られた依頼を見分ける。トークンあり / なし / でたらめを送り比べ、SameSite Cookie や二重送信防止との違いも整理 |
| 応用・その他 | **エラー処理とエラーページ** | 入力の誤り・業務上の都合・システムの異常の切り分け。`web.xml` でのエラーページの割り当て、JSP の `errorPage` 属性、非同期通信での返し方 |
| 複数サーバー・共通化 | **共通処理を JAR に切り出す** | 別プロジェクトにして JAR にし、それぞれの WAR に同梱する。クラスごとの実際の読み込み元を一覧にするので「共有ではなく同梱」が目で見える。Eclipse / Ant / Maven のビルド設定を並べて比較 |
| 複数サーバー・共通化 | **インタフェースで切り離す** | JAR だけでは「共通側がアプリの事情を知ってしまう」問題は解けない。共通側はインタフェースだけを持ち、実装は ServiceLoader でアプリ側から差し替える |
| 複数サーバー・共通化 | **共通化できないもの（状態）** | 共通 JAR を別のクラスローダで読み直して「もう 1 台」を作り、`static` の採番が重複する様子と、DB に寄せると重複しない様子を並べる |
| 応用・その他 | **フィルタで共通処理をはさむ** | 3 つのフィルタが呼ばれる順番を 1 往復ぶん記録して表示。`chain.doFilter` を呼ばずに止めるとどうなるか |
| 応用・その他 | **国際化（多言語表示）** | 文字を `properties` にまとめてロケールで切り替える。`Accept-Language`、探索順、日付・数値・通貨・タイムゾーンの書式 |
| 応用・その他 | **トランザクション** | 口座間の振替で commit と rollback。使わずに途中で失敗させると、出金だけが確定して合計が合わなくなる |
| 応用・その他 | **リスナー（Listener）** | アプリの起動・停止、セッションの作成・破棄、値の出し入れを捕まえる。呼ぶのはコンテナ。後始末を書かないとメモリが残る理由まで |
| 応用・その他 | **非同期処理（AsyncContext）** | コンテナのスレッドを先に返し、別のスレッドで応答する。同期と並べて実行、時間切れの返し方、同時に投げたときの順番待ち |
| テスト | **単体テストの基本（JUnit 5・境界値）** | 注文金額の計算を題材に、準備・実行・検証の 3 段組み、境界値の選び方、`@ParameterizedTest`、`assertThrows`。画面で境界値を試しながらテストコードと見比べられる |
| テスト | **テストダブルでデータベースから切り離す** | リポジトリをインターフェースにして偽物に差し替え、`Clock` を止めて受注番号を固定する。スタブ・フェイク・スパイ・モックの違い、「保存していないこと」の確かめ方 |
| テスト | **Servlet を単体テストする** | Tomcat を起動せずに `doGet` / `doPost` を直接呼ぶ。偽の `HttpServletRequest` / `HttpServletResponse` を作り、forward 先・リダイレクト先・画面に渡した値を検証する |

### エラーページについて

すべての画面に共通のエラーページを `src/main/webapp/WEB-INF/views/error/` に置き、
`web.xml` の `<error-page>` から呼び出しています。

| ファイル | 呼ばれるとき |
| --- | --- |
| `404.jsp` | ページが見つからないとき |
| `500.jsp` | 受け止められなかった例外、およびステータス 500 |
| `error.jsp` | 400 / 403 / 405（見出しだけをコードで切り替える共通ページ） |
| `application-error.jsp` | 業務例外（`ApplicationException`）のとき |

仕組みは「応用・その他 > エラー処理とエラーページ」のサンプルで解説しています。

### データベースについて

「一覧・検索」「ファイル」「インクリメンタルサーチ」「トランザクション」「テスト」のサンプルは
**H2 Database** を使っています。
アプリの中でメモリ上に動かす組み込みデータベースなので、
`docker compose up` だけで動き、別途 DB サーバを用意する必要はありません。

- 接続の入口は `common/Database.java`（`jdbc:h2:mem:servlet-sample`）
- テーブルの作成とサンプルデータの投入は、それぞれのサンプルの DAO が行います
- **アプリを再起動すると保存したデータは消えます**（サンプル用の割り切りです）

---

## 10. 座学メモ（読み物）

<http://localhost:8080/topics>

サンプルは「画面を触って、ソースを読む」形式ですが、Web アプリの話には
**1 台の localhost では再現できないこと**と、**コードではなく判断の話**がいくつもあります。

- サーバを 2 台に増やしたら、ときどきログアウトするようになった
- 同時に 200 人が使い始めたら、画面が返ってこなくなった
- 本番だけ Cookie が消える。本番だけ時刻が 9 時間ずれる
- Servlet に全部書くか、クラスを分けるか

こうした話はデモを作っても「動いているところ」しか見えないため、
読むだけのメモとして別に置いています。
各メモの最後には関連するサンプルへのリンクがあり、「読む → 触る」でたどれます。

現在は以下の 11 件です。

| グループ | メモ | 内容 |
| --- | --- | --- |
| 動く仕組み | **リクエストが届いて返るまで** | DNS・TCP・リバースプロキシ・コネクタ・スレッド・フィルタ・バッファ。症状からどこを見るかを決めるための地図 |
| 動く仕組み | **画面からどの Servlet が呼ばれるか** | `action` と `@WebServlet`、`method` と `doPost`、`name` と `getParameter`… 画面と Servlet をつなぐ「同じ文字列」をクリックで光らせる対応図と、フィルタを含む 1 往復をステップ実行で追う流れ図。既存コードの逆引き手順と症状表 |
| 動く仕組み | **Servlet コンテナと WAR** | main を書いていないのに動く理由。WAR の中身、`WEB-INF` が公開されない理由、クラスローダ、JSP が Java に変換される仕組み、配備の形 |
| 動く仕組み | **スレッドとプール** | リクエスト 1 本 = スレッド 1 本。遅い画面 1 つが全体を止める理屈、DB コネクションプールとの関係、スレッドダンプの読み方 |
| 動く仕組み | **セッションはどこにあるか** | Cookie で往復しているのは ID だけ。サーバが 2 台になると消える理由と 4 つの対処、入れてよい値・よくない値 |
| 設計と作法 | **どこに何を書くか** | Servlet / Service / DAO の分け方。分ける基準は「何が変わったら直すか」。トランザクション境界と、分けすぎの見分け方 |
| 設計と作法 | **例外とログ** | 入力の誤り・業務上の都合・システムの異常の切り分け。握りつぶさない、原因を捨てない、リクエスト ID で 1 件ぶんをつなげる |
| 設計と作法 | **業務 Web のセキュリティ全体像** | 「入口で信じない・出口で加工する」。出す先ごとの対策一覧、認可漏れ、パスワード、アップロード、依存ライブラリ |
| 設計と作法 | **「遅い」と言われたときに見るところ** | 測ってから直す手順。N+1・全件取得・索引なしの三点セット、往復回数、キャッシュを入れる順番 |
| 本番とこの先 | **localhost と本番の違い** | HTTPS 終端で崩れる値、`X-Forwarded-For`、Cookie 属性、設定の外出し、消えるファイル、タイムゾーン、無停止デプロイ |
| 本番とこの先 | **javax から jakarta へ、そしてフレームワークへ** | 名前空間が変わった理由と移行手順、Spring MVC が Servlet 1 個である話、次に学ぶことの順番 |

追加の手順は **[docs/ADD_SAMPLE.md](docs/ADD_SAMPLE.md#座学メモ読み物を追加する)** にあります。
