<%--
  【座学メモ】画面からどの Servlet が呼ばれるか（action・url-pattern・フィルタ）

  本文のほかに、動く図を 2 つ置いています。
    対応図 (.route-linker) … 画面と Servlet に書いた「同じ文字列」をクリックで光らせる
    流れ図 (.route-flow)   … 1 往復を 1 ステップずつ追う

  図の中身 (コード・説明) はすべてこの JSP の HTML に書き、
  下の scripts では「どれを見せるか」を切り替えているだけです。
  JavaScript が動かない環境では、中身がそのまま読み物として並びます。

  コード例の中の EL は、${'${ctx}'} のように書いて文字のまま出しています
  (そのまま書くと、このページを表示するときに JSP が評価してしまうため)。
--%>
<%@ page contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" %>
<%@ taglib prefix="c" uri="http://java.sun.com/jsp/jstl/core" %>
<%@ taglib prefix="t" tagdir="/WEB-INF/tags" %>
<c:set var="ctx" value="${pageContext.request.contextPath}" />
<t:topic topicId="view-to-servlet">

  <jsp:attribute name="scripts">
    <script>
      (function () {
        'use strict';

        // JSP の中に書く JavaScript なので、テンプレートリテラル (バッククォート) は使いません
        // (JSP からは EL に見えてしまうため)。文字列は + でつなぎます。

        function each(list, fn) {
          Array.prototype.forEach.call(list, fn);
        }

        function words(text) {
          return (text || '').split(/\s+/).filter(function (word) { return word; });
        }

        function reducedMotion() {
          return window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches;
        }

        // ============================================================== 対応図
        // .route-token の data-link が同じもの同士を光らせる。
        // data-break を持つトークンは「わざとずらしてみる」で書き換える (空文字なら「消した」扱い)。
        function setupLinker(root) {
          var tokens = root.querySelectorAll('.route-token');
          var chips = root.querySelectorAll('[data-link-chip]');
          var notes = root.querySelectorAll('[data-link-note]');
          var notesBox = root.querySelector('.route-linker__notes');
          var breakButton = root.querySelector('[data-route-break]');
          var current = null;
          var brokenToken = null;

          each(tokens, function (token) {
            token.setAttribute('data-original', token.textContent);
            token.setAttribute('tabindex', '0');
            token.setAttribute('role', 'button');
            token.addEventListener('click', function () {
              select(token.getAttribute('data-link'), true);
            });
            token.addEventListener('keydown', function (event) {
              if (event.key === 'Enter' || event.key === ' ') {
                event.preventDefault();
                select(token.getAttribute('data-link'), true);
              }
            });
          });

          each(chips, function (chip) {
            chip.addEventListener('click', function () {
              select(chip.getAttribute('data-link-chip'), false);
            });
          });

          breakButton.addEventListener('click', function () {
            if (brokenToken) {
              restore();
            } else {
              breakCurrent();
            }
          });

          function select(key, fromCode) {
            restore();
            current = key;
            each(tokens, function (token) {
              token.classList.toggle('is-on', token.getAttribute('data-link') === key);
            });
            each(chips, function (chip) {
              chip.setAttribute('aria-pressed', String(chip.getAttribute('data-link-chip') === key));
            });
            each(notes, function (note) {
              note.classList.toggle('is-current', note.getAttribute('data-link-note') === key);
            });
            breakButton.hidden = !breakableToken(key);

            // コードの側から選んだときは、説明が画面の外なら見える位置まで寄せる
            if (fromCode) {
              var rect = notesBox.getBoundingClientRect();
              if (rect.top < 0 || rect.bottom > window.innerHeight) {
                notesBox.scrollIntoView({ block: 'nearest', behavior: reducedMotion() ? 'auto' : 'smooth' });
              }
            }
          }

          function breakableToken(key) {
            return root.querySelector('.route-token[data-link="' + key + '"][data-break]');
          }

          function breakCurrent() {
            var token = breakableToken(current);
            if (!token) {
              return;
            }
            var wrong = token.getAttribute('data-break');
            if (wrong === '') {
              token.classList.add('is-removed');
            } else {
              token.textContent = wrong;
              token.classList.add('is-broken');
            }
            brokenToken = token;
            root.classList.add('is-broken');
            breakButton.setAttribute('aria-pressed', 'true');
            breakButton.textContent = '元に戻す';
          }

          function restore() {
            if (brokenToken) {
              brokenToken.textContent = brokenToken.getAttribute('data-original');
              brokenToken.classList.remove('is-broken');
              brokenToken.classList.remove('is-removed');
              brokenToken = null;
            }
            root.classList.remove('is-broken');
            breakButton.setAttribute('aria-pressed', 'false');
            breakButton.textContent = 'わざとずらしてみる';
          }

          root.classList.add('is-ready');
          select(chips[0].getAttribute('data-link-chip'), false);
        }

        // ============================================================== 流れ図
        // 場面 (section[data-scenario]) ごとに、ステップ (li) を 1 つずつ見せる。
        //   data-at     … そのステップで光らせる箱 (空白区切りで複数可)
        //   data-dir    … go / back / stop / inside / new (new はブラウザが送り直した = 数え直し)
        //   data-skip   … そのステップで「通らない」と見せる箱
        //   data-packet … 上を動く吹き出しの文字 (省略すると前のステップのまま)
        //   data-names  … 箱の名前の付け替え  例: servlet=LoginServlet|/login
        var DIRECTIONS = {
          go: '→ 行き',
          back: '← 帰り',
          stop: '■ ここで折り返す',
          inside: '↪ サーバの中で移動',
          'new': '↻ 新しいリクエスト'
        };

        function setupFlow(root) {
          var stage = root.querySelector('.route-stage');
          var packet = root.querySelector('.route-packet');
          var packetLabel = root.querySelector('.route-packet__label');
          var tabs = root.querySelector('.route-flow__tabs');
          var lead = root.querySelector('.route-flow__lead');
          var stepBox = root.querySelector('.route-step');
          var dots = root.querySelector('.route-dots');
          var buttons = {
            first: root.querySelector('[data-route-first]'),
            prev: root.querySelector('[data-route-prev]'),
            next: root.querySelector('[data-route-next]'),
            play: root.querySelector('[data-route-play]')
          };

          var lanes = {};
          each(root.querySelectorAll('[data-lane]'), function (lane) {
            var name = lane.querySelector('.route-lane__name');
            var note = lane.querySelector('.route-lane__note');
            lanes[lane.getAttribute('data-lane')] = {
              el: lane,
              name: name,
              note: note,
              defaultName: name.textContent,
              defaultNote: note ? note.textContent : ''
            };
          });

          var scenarios = [];
          each(root.querySelectorAll('[data-scenario]'), function (section) {
            scenarios.push({
              label: section.getAttribute('data-label'),
              lead: section.querySelector('.route-scenario__lead'),
              names: section.getAttribute('data-names'),
              skip: words(section.getAttribute('data-skip')),
              steps: section.querySelectorAll('.route-steps > li')
            });
          });

          var state = { scenario: -1, step: 0, timer: null, at: [] };

          scenarios.forEach(function (scenario, index) {
            var tab = document.createElement('button');
            tab.type = 'button';
            tab.className = 'route-tab';
            tab.textContent = scenario.label;
            tab.addEventListener('click', function () {
              stop();
              show(index, 0);
            });
            tabs.appendChild(tab);
          });

          buttons.first.addEventListener('click', function () { stop(); show(state.scenario, 0); });
          buttons.prev.addEventListener('click', function () { stop(); show(state.scenario, state.step - 1); });
          buttons.next.addEventListener('click', function () { stop(); show(state.scenario, state.step + 1); });
          buttons.play.addEventListener('click', function () {
            if (state.timer) {
              stop();
            } else {
              play();
            }
          });

          // 図の中にフォーカスがあるときは ← → キーでも進める
          root.addEventListener('keydown', function (event) {
            if (event.key === 'ArrowRight') {
              stop();
              show(state.scenario, state.step + 1);
            } else if (event.key === 'ArrowLeft') {
              stop();
              show(state.scenario, state.step - 1);
            }
          });

          window.addEventListener('resize', placePacket);

          function show(scenarioIndex, stepIndex) {
            var scenario = scenarios[scenarioIndex];
            var total = scenario.steps.length;
            var focused = root.contains(document.activeElement) ? document.activeElement : null;
            stepIndex = Math.max(0, Math.min(stepIndex, total - 1));

            if (scenarioIndex !== state.scenario) {
              buildDots(scenario);
              lead.innerHTML = '';
              if (scenario.lead) {
                each(scenario.lead.childNodes, function (node) { lead.appendChild(node.cloneNode(true)); });
              }
              each(tabs.children, function (tab, index) {
                tab.setAttribute('aria-pressed', String(index === scenarioIndex));
              });
            }
            state.scenario = scenarioIndex;
            state.step = stepIndex;

            var step = scenario.steps[stepIndex];
            var at = words(step.getAttribute('data-at'));
            var skip = scenario.skip.concat(words(step.getAttribute('data-skip')));

            // このリクエストが始まったステップ (ブラウザが送り直したら、そこから数え直す)
            var start = 0;
            for (var i = stepIndex; i >= 0; i--) {
              if (scenario.steps[i].getAttribute('data-dir') === 'new') {
                start = i;
                break;
              }
            }
            var passed = {};
            for (var j = start; j < stepIndex; j++) {
              words(scenario.steps[j].getAttribute('data-at')).forEach(function (id) { passed[id] = true; });
            }

            // 箱の名前 : 場面の既定 → ここまでのステップでの付け替え、の順に重ねる
            var names = {};
            applyNames(names, scenario.names);
            for (var k = 0; k <= stepIndex; k++) {
              applyNames(names, scenario.steps[k].getAttribute('data-names'));
            }

            Object.keys(lanes).forEach(function (id) {
              var lane = lanes[id];
              var renamed = names[id];
              var isCurrent = at.indexOf(id) >= 0;
              lane.name.textContent = renamed ? renamed.name : lane.defaultName;
              if (lane.note) {
                lane.note.textContent = renamed ? renamed.note : lane.defaultNote;
              }
              lane.el.classList.toggle('is-current', isCurrent);
              lane.el.classList.toggle('is-passed', !isCurrent && passed[id] === true);
              lane.el.classList.toggle('is-skipped', !isCurrent && skip.indexOf(id) >= 0);
            });

            var dir = step.getAttribute('data-dir') || 'go';
            var packetText = packetAt(scenario, stepIndex);
            packet.className = 'route-packet route-packet--' + dir;
            packetLabel.textContent = packetText;
            state.at = at;
            placePacket();

            // 説明 : ステップの li の中身をそのまま写す
            stepBox.innerHTML = '';
            var meta = document.createElement('div');
            meta.className = 'route-step__meta';
            meta.appendChild(label('span', 'route-step__count', (stepIndex + 1) + ' / ' + total));
            meta.appendChild(label('span', 'route-dir route-dir--' + dir, DIRECTIONS[dir] || dir));
            if (packetText) {
              meta.appendChild(label('code', 'route-step__packet', packetText));
            }
            stepBox.appendChild(meta);
            each(step.children, function (child) { stepBox.appendChild(child.cloneNode(true)); });

            each(dots.children, function (dot, index) {
              dot.classList.toggle('is-current', index === stepIndex);
              dot.classList.toggle('is-done', index < stepIndex);
              if (index === stepIndex) {
                dot.setAttribute('aria-current', 'step');
              } else {
                dot.removeAttribute('aria-current');
              }
            });

            buttons.first.disabled = stepIndex === 0;
            buttons.prev.disabled = stepIndex === 0;
            buttons.next.disabled = stepIndex === total - 1;

            // 押したボタンが使えなくなったら、次に押しそうなボタンへフォーカスを移す
            if (focused && focused.disabled) {
              (stepIndex === 0 ? buttons.next : buttons.first).focus();
            }
          }

          function buildDots(scenario) {
            dots.innerHTML = '';
            each(scenario.steps, function (step, index) {
              var title = step.querySelector('.route-step__title');
              var text = 'ステップ ' + (index + 1) + (title ? '：' + title.textContent : '');
              var dot = document.createElement('button');
              dot.type = 'button';
              dot.className = 'route-dot';
              dot.title = text;
              dot.setAttribute('aria-label', text);
              dot.addEventListener('click', function () {
                stop();
                show(state.scenario, index);
              });
              dots.appendChild(dot);
            });
          }

          function applyNames(target, text) {
            if (!text) {
              return;
            }
            text.split(';').forEach(function (pair) {
              var at = pair.indexOf('=');
              if (at < 0) {
                return;
              }
              var parts = pair.slice(at + 1).split('|');
              target[pair.slice(0, at).trim()] = {
                name: parts[0].trim(),
                note: parts.length > 1 ? parts[1].trim() : ''
              };
            });
          }

          function packetAt(scenario, stepIndex) {
            for (var i = stepIndex; i >= 0; i--) {
              var text = scenario.steps[i].getAttribute('data-packet');
              if (text) {
                return text;
              }
            }
            return '';
          }

          // 吹き出しを、いま光っている箱の真上へ動かす (はみ出す分は内側に寄せ、矢印だけ箱を指す)
          function placePacket() {
            if (!state.at.length) {
              packet.style.visibility = 'hidden';
              return;
            }
            var stageRect = stage.getBoundingClientRect();
            var left = Infinity;
            var right = -Infinity;
            state.at.forEach(function (id) {
              var rect = lanes[id].el.getBoundingClientRect();
              left = Math.min(left, rect.left);
              right = Math.max(right, rect.right);
            });
            var center = (left + right) / 2 - stageRect.left;
            var half = packet.offsetWidth / 2;
            var x = Math.max(half, Math.min(stageRect.width - half, center));
            packet.style.left = x + 'px';
            packet.style.setProperty('--route-arrow', (center - x) + 'px');
            packet.style.visibility = '';
          }

          function play() {
            if (state.step >= scenarios[state.scenario].steps.length - 1) {
              show(state.scenario, 0);
            }
            state.timer = window.setInterval(function () {
              if (state.step >= scenarios[state.scenario].steps.length - 1) {
                stop();
                return;
              }
              show(state.scenario, state.step + 1);
            }, 3500);
            buttons.play.textContent = '❚❚ 止める';
            buttons.play.setAttribute('aria-pressed', 'true');
          }

          function stop() {
            if (state.timer) {
              window.clearInterval(state.timer);
              state.timer = null;
            }
            buttons.play.textContent = '▶ 自動で進める';
            buttons.play.setAttribute('aria-pressed', 'false');
          }

          function label(tag, className, text) {
            var element = document.createElement(tag);
            element.className = className;
            element.textContent = text;
            return element;
          }

          root.classList.add('is-ready');
          // 最初の 1 回は吹き出しを動かさずに置く
          packet.style.transition = 'none';
          show(0, 0);
          window.requestAnimationFrame(function () {
            window.requestAnimationFrame(function () { packet.style.transition = ''; });
          });
        }

        each(document.querySelectorAll('[data-route-linker]'), setupLinker);
        each(document.querySelectorAll('[data-route-flow]'), setupFlow);
      })();
    </script>
  </jsp:attribute>

  <jsp:body>

  <p>
    フォームの送信ボタンを押すと、どこかの Servlet の <code>doPost</code> が動きます。
    でも JSP をいくら眺めても、<strong>Servlet のクラス名はどこにも書いてありません</strong>。
    では何が「この画面からはこの Servlet」を決めているのか。
    このメモでは、画面に書いた 1 行と、それによって呼ばれる側の 1 行を、
    クリックとステップ実行で突き合わせていきます。
  </p>
  <p class="text-muted small">
    全体の地図は「<a href="${ctx}/topics/request-lifecycle">リクエストが届いて返るまで</a>」にあります。
    このメモは、その中の「⑤ フィルタ → Servlet → JSP」を、画面の側から拡大したものです。
  </p>

  <h2>画面に書くのは「住所」だけ</h2>
  <p>
    ブラウザが Servlet について知っていることは、何もありません。
    ブラウザが送るのは <strong>URL とメソッドと入力値</strong>だけです。
    その URL を読んで、どの Servlet に渡すかを決めているのは Tomcat です。
  </p>
<pre class="topic-figure">画面 (JSP) に書いてあるもの
  &lt;form action="${'${ctx}'}/orders" method="post"&gt;
          │
          ▼  ブラウザが送るのは URL だけ
  POST /shop/orders     (例のアプリは /shop に配備しているとします)
          │
          ▼  Tomcat が URL を読んで行き先を決める
  /shop    → どのアプリか（コンテキストパス）
  /orders  → どの Servlet か（url-pattern。ここでは @WebServlet("/orders")）
  POST     → doGet か doPost か（HTTP メソッド）
          │
          ▼  その前に、URL が当たるフィルタを全部通る（web.xml の filter-mapping）
  OrderServlet#doPost が動く</pre>
  <p>
    たとえるなら、画面は<strong>宛先の住所だけを書いて手紙を出し</strong>、
    Servlet は<strong>その住所の表札（url-pattern）を掲げて待っている</strong>関係です。
    誰が受け取るかを画面は知りませんし、知る必要もありません。
    その代わり、<strong>両側に同じ文字列を書いておかないとつながりません</strong>。
  </p>

  <h2>同じ文字列をクリックで確かめる</h2>
  <p>
    注文画面（<code>order.jsp</code>）・受け付ける Servlet（<code>OrderServlet</code>）・
    結果の画面（<code>done.jsp</code>）・フィルタの設定（<code>web.xml</code>）を並べました。
    コードの下線のところか、上の番号を押すと、<strong>対応している箇所が同時に光ります</strong>。
    「わざとずらしてみる」を押すと、画面の側を書き間違えたときに何が起きるかが出ます。
  </p>

  <div class="route-linker" data-route-linker>

    <div class="route-linker__chips" role="group" aria-label="光らせるつなぎ目を選ぶ">
      <button type="button" class="route-chip" data-link-chip="url" aria-pressed="false">
        <span class="route-chip__no">1</span>URL
      </button>
      <button type="button" class="route-chip" data-link-chip="method" aria-pressed="false">
        <span class="route-chip__no">2</span>method と doPost
      </button>
      <button type="button" class="route-chip" data-link-chip="get" aria-pressed="false">
        <span class="route-chip__no">3</span>リンクと doGet
      </button>
      <button type="button" class="route-chip" data-link-chip="param" aria-pressed="false">
        <span class="route-chip__no">4</span>name と getParameter
      </button>
      <button type="button" class="route-chip" data-link-chip="attr" aria-pressed="false">
        <span class="route-chip__no">5</span>属性名と EL
      </button>
      <button type="button" class="route-chip" data-link-chip="view" aria-pressed="false">
        <span class="route-chip__no">6</span>forward 先
      </button>
      <button type="button" class="route-chip" data-link-chip="ctx" aria-pressed="false">
        <span class="route-chip__no">7</span>${'${ctx}'}
      </button>
      <button type="button" class="route-chip" data-link-chip="filter" aria-pressed="false">
        <span class="route-chip__no">8</span>フィルタ
      </button>
    </div>

    <div class="route-linker__notes" aria-live="polite">

      <div class="route-note" data-link-note="url">
        <p class="route-note__title"><span class="route-chip__no">1</span>action の URL と @WebServlet が同じ文字列だから</p>
        <p>
          画面の <code>action="${'${ctx}'}/orders"</code> から、先頭の <code>${'${ctx}'}</code>（アプリの置き場所）を除いた
          <code>/orders</code> が、<code>@WebServlet("/orders")</code> と一致しています。
          Tomcat はこの一致を見て <code>OrderServlet</code> を選びます。
          <code>done.jsp</code> のリンクも同じ <code>/orders</code> なので、同じ Servlet に届きます。
        </p>
        <div class="route-note__broken">
          <p class="mb-1"><span class="route-note__broken-label">ずらすと：</span><code>/order</code>（s が抜けた）にすると <strong>404 Not Found</strong></p>
          <p class="mb-0">
            どの url-pattern にも当たらないので、静的ファイル用の既定の Servlet が受け取り、
            「そんなファイルは無い」と返します。<code>OrderServlet</code> には 1 行も届かないので、
            Servlet にログを仕込んでも何も出ません。
          </p>
        </div>
      </div>

      <div class="route-note" data-link-note="method">
        <p class="route-note__title"><span class="route-chip__no">2</span>method="post" だから doPost</p>
        <p>
          Tomcat が呼ぶのは Servlet の <code>service()</code> で、その中で HTTP メソッドを見て
          <code>doGet</code> / <code>doPost</code> に振り分けています。
          <code>method="post"</code> で送ったので <code>doPost</code> が呼ばれます。
          <strong>URL が同じでも、メソッドが違えば動くメソッドが違います。</strong>
        </p>
        <div class="route-note__broken">
          <p class="mb-1"><span class="route-note__broken-label">ずらすと：</span><code>method</code> を書き忘れると <strong>GET で送られる</strong></p>
          <p class="mb-0">
            <code>doGet</code> が呼ばれ、入力画面がもう一度出るだけです。<strong>エラーにならない</strong>ので気付きにくく、
            入力値は <code>?itemCode=…&amp;quantity=…</code> として URL に付いて見えてしまいます。
            <code>doGet</code> を書いていない Servlet なら <strong>405 Method Not Allowed</strong> です。
          </p>
        </div>
      </div>

      <div class="route-note" data-link-note="get">
        <p class="route-note__title"><span class="route-chip__no">3</span>リンクは必ず GET。だから doGet</p>
        <p>
          <code>&lt;a href&gt;</code> で移動すると、必ず GET で送られます。行き先は同じ <code>/orders</code> でも、
          呼ばれるのは <code>doGet</code> です。アドレスバーに URL を入れたときも、ブックマークから開いたときも GET です。
          「GET で画面を出し、POST で受け付ける」と、<strong>1 つの URL を 2 つのメソッドで使い分ける</strong>のはよくある形です。
        </p>
        <div class="route-note__broken">
          <p class="mb-1"><span class="route-note__broken-label">ずらすと：</span><code>doGet</code> を書いていないと <strong>405 Method Not Allowed</strong></p>
          <p class="mb-0">
            <code>HttpServlet</code> がもともと持っている <code>doGet</code> は、
            「このメソッドは受け付けません」と返すだけの中身になっているためです。
          </p>
        </div>
      </div>

      <div class="route-note" data-link-note="param">
        <p class="route-note__title"><span class="route-chip__no">4</span>name 属性と getParameter の引数が同じだから</p>
        <p>
          送信されるのは <code>name</code> を付けた入力欄だけで、
          <code>itemCode=A-01&amp;quantity=2</code> のように「name=値」の形で届きます。
          Servlet ではその name を <code>getParameter</code> に渡して取り出します。
          <code>id</code> 属性ではありません。大文字・小文字も区別されます。
        </p>
        <div class="route-note__broken">
          <p class="mb-1"><span class="route-note__broken-label">ずらすと：</span><code>name="itemcode"</code>（c が小文字）にすると <strong>null が返る</strong></p>
          <p class="mb-0">
            エラーにはなりません。あとで <code>NullPointerException</code> になるか、
            入力したのに「未入力です」と言われて首をかしげることになります。
          </p>
        </div>
      </div>

      <div class="route-note" data-link-note="attr">
        <p class="route-note__title"><span class="route-chip__no">5</span>setAttribute の名前で JSP から取り出す</p>
        <p>
          <code>req.setAttribute("order", order)</code> の <code>"order"</code> が、
          JSP の <code>${'${order.itemName}'}</code> の <code>order</code> です
          （<code>.itemName</code> は <code>getItemName()</code> を呼ぶ書き方）。
          リクエストに載せた値は、forward した先の JSP までは持ち越されます。redirect すると消えます。
        </p>
        <div class="route-note__broken">
          <p class="mb-1"><span class="route-note__broken-label">ずらすと：</span><code>"result"</code> という名前で入れると <strong>空欄のまま表示される</strong></p>
          <p class="mb-0">
            EL は見つからない名前を空文字として出すので、<strong>エラーにもログにも何も出ません</strong>。
            ここに挙げたつなぎ目の中で、いちばん気付きにくいずれです。
          </p>
        </div>
      </div>

      <div class="route-note" data-link-note="view">
        <p class="route-note__title"><span class="route-chip__no">6</span>forward に書くのは URL ではなく「ファイルの場所」</p>
        <p>
          Servlet が画面を返すときは、JSP の<strong>ファイルの場所</strong>を書いて forward します。
          サーバの中での移動なので、ブラウザからは開けない <code>/WEB-INF/</code> の下も開けます。
          <code>${'${ctx}'}</code> は付けません。ブラウザは移動したことを知らないので、
          アドレスバーは <code>/shop/orders</code> のままです。
        </p>
        <div class="route-note__broken">
          <p class="mb-1"><span class="route-note__broken-label">ずらすと：</span><code>"done.jsp"</code> とだけ書くと <strong>404</strong></p>
          <p class="mb-0">
            いまの URL（<code>/orders</code>）から見た相対パスとして探され、そこにファイルは無いからです。
            <strong>URL は合っているのに 404</strong> になる、紛らわしい形です。
          </p>
        </div>
      </div>

      <div class="route-note" data-link-note="ctx">
        <p class="route-note__title"><span class="route-chip__no">7</span>${'${ctx}'} はアプリの置き場所</p>
        <p>
          JSP の先頭で <code>&lt;c:set var="ctx" value="${'${pageContext.request.contextPath}'}" /&gt;</code>
          としておいた変数です。アプリを <code>/shop</code> に配備すれば <code>/shop</code>、ROOT に配備すれば空文字になります。
          画面の URL（<code>action</code> / <code>href</code> / <code>src</code>）には付け、
          url-pattern や forward 先には<strong>付けません</strong>。
          Tomcat は先頭のコンテキストパスでアプリを選び、残りで Servlet を選ぶからです。
        </p>
        <div class="route-note__broken">
          <p class="mb-1"><span class="route-note__broken-label">ずらすと：</span><code>${'${ctx}'}</code> を付け忘れると <strong>配備先によって 404</strong></p>
          <p class="mb-0">
            ROOT に配備しているうちは動きます。<code>/shop</code> に配備したとたん、
            ブラウザは <code>/orders</code> という<strong>別のアプリ</strong>を探しに行って 404 になります。
            手元では気付けないずれです（「<a href="${ctx}/samples/basic/context-path">コンテキストパスと相対パス</a>」）。
          </p>
        </div>
      </div>

      <div class="route-note" data-link-note="filter">
        <p class="route-note__title"><span class="route-chip__no">8</span>フィルタは画面にも Servlet にも出てこない</p>
        <p>
          注文の前に「ログインしているか」を確かめる <code>loginFilter</code> は、
          <code>order.jsp</code> にも <code>OrderServlet</code> にも書かれていません。
          <code>web.xml</code> の <code>&lt;filter-mapping&gt;</code> の url-pattern が URL に当たれば、
          Servlet より先に<strong>必ず</strong>通ります。<code>/*</code> はすべての URL、
          <code>/orders/*</code> は <code>/orders</code> とその下すべてです。
          いくつも当たれば、<code>&lt;filter-mapping&gt;</code> を<strong>書いた順</strong>に通ります。
        </p>
        <div class="route-note__broken">
          <p class="mb-1"><span class="route-note__broken-label">ずらすと：</span><code>/order/*</code> と書き間違えると <strong>何も起きない（ように見える）</strong></p>
          <p class="mb-0">
            画面は普通に動きます。ただ、<strong>ログインしていない人でも注文できる</strong>ようになります。
            フィルタのずれは「画面が壊れる」ではなく「守りが消える」形で出るので、
            「弾かれること」をテストで確かめておく必要があります。
          </p>
        </div>
      </div>

    </div>

    <div class="route-linker__actions">
      <button type="button" class="btn btn-sm btn-outline-danger" data-route-break aria-pressed="false">わざとずらしてみる</button>
      <span class="text-muted small ml-2">画面側の 1 か所を書き間違えたことにして、何が起きるかを見ます</span>
    </div>

    <div class="route-linker__files">

      <figure class="route-file route-file--form">
        <figcaption class="route-file__head">
          <span class="route-file__kind route-file__kind--view">画面</span>
          <span class="route-file__path">/WEB-INF/views/order/<span class="route-token" data-link="view">order.jsp</span></span>
        </figcaption>
<pre class="route-code">&lt;form action="<span class="route-token" data-link="ctx" data-break="">${'${ctx}'}</span><span class="route-token" data-link="url" data-break="/order">/orders</span>"
      <span class="route-token" data-link="method" data-break="">method="post"</span>&gt;
  &lt;input type="text" <span class="route-token" data-link="param" data-break="name=&quot;itemcode&quot;">name="itemCode"</span>&gt;
  &lt;input type="number" <span class="route-token" data-link="param">name="quantity"</span>&gt;
  &lt;button&gt;注文する&lt;/button&gt;
&lt;/form&gt;</pre>
      </figure>

      <figure class="route-file route-file--done">
        <figcaption class="route-file__head">
          <span class="route-file__kind route-file__kind--view">画面</span>
          <span class="route-file__path">/WEB-INF/views/order/<span class="route-token" data-link="view">done.jsp</span></span>
        </figcaption>
<pre class="route-code">&lt;p&gt;<span class="route-token" data-link="attr">${'${order.itemName}'}</span> を
   <span class="route-token" data-link="attr">${'${order.quantity}'}</span> 個受け付けました&lt;/p&gt;

<span class="route-token" data-link="get">&lt;a href=</span>"<span class="route-token" data-link="ctx">${'${ctx}'}</span><span class="route-token" data-link="url">/orders</span>"&gt;続けて注文&lt;/a&gt;</pre>
      </figure>

      <figure class="route-file route-file--config">
        <figcaption class="route-file__head">
          <span class="route-file__kind route-file__kind--config">設定</span>
          <span class="route-file__path">/WEB-INF/web.xml</span>
          <span class="route-file__aside">（&lt;filter&gt; の宣言は省略）</span>
        </figcaption>
<pre class="route-code">&lt;filter-mapping&gt;
  &lt;filter-name&gt;logFilter&lt;/filter-name&gt;
  &lt;url-pattern&gt;<span class="route-token" data-link="filter">/*</span>&lt;/url-pattern&gt;
&lt;/filter-mapping&gt;
&lt;filter-mapping&gt;
  &lt;filter-name&gt;loginFilter&lt;/filter-name&gt;
  &lt;url-pattern&gt;<span class="route-token" data-link="filter" data-break="/order/*">/orders/*</span>&lt;/url-pattern&gt;
&lt;/filter-mapping&gt;</pre>
      </figure>

      <figure class="route-file route-file--servlet">
        <figcaption class="route-file__head">
          <span class="route-file__kind route-file__kind--servlet">Servlet</span>
          <span class="route-file__path">OrderServlet.java</span>
        </figcaption>
<pre class="route-code"><span class="route-token" data-link="url">@WebServlet("/orders")</span>
public class OrderServlet
    extends HttpServlet {

  <span class="route-code__comment">// 入力画面を出す</span>
  protected void <span class="route-token" data-link="get" data-break="">doGet</span>(
      HttpServletRequest req,
      HttpServletResponse res) throws … {
    req.getRequestDispatcher(
        <span class="route-token" data-link="view">"/WEB-INF/views/order/order.jsp"</span>)
      .forward(req, res);
  }

  <span class="route-code__comment">// 注文を受け付ける</span>
  protected void <span class="route-token" data-link="method">doPost</span>(
      HttpServletRequest req,
      HttpServletResponse res) throws … {
    String code =
        req.getParameter(<span class="route-token" data-link="param">"itemCode"</span>);
    String qty =
        req.getParameter(<span class="route-token" data-link="param">"quantity"</span>);
    Order order = service.accept(code, qty);

    req.setAttribute(<span class="route-token" data-link="attr" data-break="&quot;result&quot;">"order"</span>, order);
    req.getRequestDispatcher(
        <span class="route-token" data-link="view" data-break="&quot;done.jsp&quot;">"/WEB-INF/views/order/done.jsp"</span>)
      .forward(req, res);
  }
}</pre>
      </figure>

    </div>
  </div>

  <p>
    気付いてほしいのは、<strong>どのつなぎ目も「同じ文字列を 2 か所に書く」だけで成り立っている</strong>ことです。
    コンパイラはこの一致を確かめてくれません。1 文字ずれてもビルドは通り、
    動かして初めて 404 や null として表に出ます。
  </p>

  <h2>1 往復を追いかける</h2>
  <p>
    次は時間の流れで見ます。上の場面を選んで「次へ」を押すと、リクエストが箱から箱へ移っていきます。
    各ステップの下には、<strong>そこへ進む決め手になった記述</strong>を出しています。
    例のアプリは <code>/shop</code> に配備していて（<code>${'${ctx}'}</code> = <code>/shop</code>）、
    フィルタは上の <code>web.xml</code> のとおり 2 つ掛かっているとします。
  </p>

  <div class="route-flow" data-route-flow>
    <div class="route-flow__tabs" role="group" aria-label="場面を選ぶ"></div>
    <p class="route-flow__lead"></p>

    <div class="route-stage">
      <ol class="route-lanes" aria-label="リクエストの通り道">
        <li class="route-lane route-lane--browser" data-lane="browser">
          <span class="route-lane__kind">ブラウザ</span>
          <span class="route-lane__name">画面</span>
          <span class="route-lane__note">HTML</span>
          <span class="route-lane__skip">通らない</span>
        </li>
        <li class="route-lane route-lane--tomcat" data-lane="tomcat">
          <span class="route-lane__kind">Tomcat</span>
          <span class="route-lane__name">振り分け</span>
          <span class="route-lane__note">URL を読む</span>
          <span class="route-lane__skip">通らない</span>
        </li>
        <li class="route-lane route-lane--filter" data-lane="f1">
          <span class="route-lane__kind">フィルタ ①</span>
          <span class="route-lane__name">logFilter</span>
          <span class="route-lane__note">/*</span>
          <span class="route-lane__skip">通らない</span>
        </li>
        <li class="route-lane route-lane--filter" data-lane="f2">
          <span class="route-lane__kind">フィルタ ②</span>
          <span class="route-lane__name">loginFilter</span>
          <span class="route-lane__note">/orders/*</span>
          <span class="route-lane__skip">通らない</span>
        </li>
        <li class="route-lane route-lane--servlet" data-lane="servlet">
          <span class="route-lane__kind">Servlet</span>
          <span class="route-lane__name">OrderServlet</span>
          <span class="route-lane__note">/orders</span>
          <span class="route-lane__skip">通らない</span>
        </li>
        <li class="route-lane route-lane--jsp" data-lane="jsp">
          <span class="route-lane__kind">JSP</span>
          <span class="route-lane__name">done.jsp</span>
          <span class="route-lane__note">WEB-INF/views</span>
          <span class="route-lane__skip">通らない</span>
        </li>
      </ol>
      <div class="route-zones" aria-hidden="true">
        <span class="route-zone route-zone--client">利用者の PC</span>
        <span class="route-zone route-zone--server">サーバ（Tomcat の中）</span>
      </div>
      <div class="route-packet" aria-hidden="true"><span class="route-packet__label"></span></div>
    </div>

    <div class="route-controls">
      <button type="button" class="btn btn-sm btn-outline-secondary" data-route-first>最初から</button>
      <button type="button" class="btn btn-sm btn-outline-secondary" data-route-prev>← 前へ</button>
      <button type="button" class="btn btn-sm btn-primary" data-route-next>次へ →</button>
      <button type="button" class="btn btn-sm btn-outline-primary" data-route-play aria-pressed="false">▶ 自動で進める</button>
      <div class="route-dots" role="group" aria-label="ステップへ移動"></div>
    </div>

    <div class="route-step" aria-live="polite"></div>

    <div class="route-scenarios">

      <%-- ===================== 場面 1 : POST → forward ===================== --%>
      <section class="route-scenario" data-scenario="forward" data-label="フォーム送信（forward）">
        <h3 class="route-scenario__title">場面 1：フォームを送信して、結果を forward で返す</h3>
        <p class="route-scenario__lead">ログイン済みの人が注文フォームを送信したとき。いちばん基本の 1 往復です。</p>
        <ol class="route-steps">
          <li data-at="browser" data-dir="go" data-packet="POST /shop/orders">
            <p class="route-step__title">ブラウザが form からリクエストを組み立てる</p>
            <p>
              「注文する」を押すと、ブラウザは <code>action</code> を送り先に、<code>method</code> をメソッドにして
              リクエストを作ります。入力欄は <code>name=値</code> の形で本文に詰められます。
              <strong>この時点では、どの Servlet が受け取るかはまだ決まっていません。</strong>ブラウザは URL しか知りません。
            </p>
            <p class="route-step__file">ブラウザに届いている HTML（<code>${'${ctx}'}</code> はサーバ側で <code>/shop</code> に置き換わっている）</p>
<pre class="route-snippet"><mark>&lt;form action="/shop/orders" method="post"&gt;</mark>
  &lt;input type="text" name="itemCode"&gt;      ← A-01 と入力
  &lt;input type="number" name="quantity"&gt;    ← 2 と入力</pre>
            <p class="route-step__file">実際に送られるリクエスト</p>
<pre class="route-snippet"><mark>POST /shop/orders</mark> HTTP/1.1
Content-Type: application/x-www-form-urlencoded

itemCode=A-01&amp;quantity=2</pre>
          </li>
          <li data-at="tomcat" data-dir="go">
            <p class="route-step__title">Tomcat がアプリと Servlet を選ぶ</p>
            <p>
              先頭の <code>/shop</code> でアプリを選び（コンテキストパス）、残りの <code>/orders</code> を
              登録されている url-pattern と照らし合わせます。完全一致の <code>@WebServlet("/orders")</code>
              が見つかるので、<code>OrderServlet</code> に決まります。
            </p>
            <p class="route-step__file">OrderServlet.java</p>
<pre class="route-snippet"><mark>@WebServlet("/orders")</mark>
public class OrderServlet extends HttpServlet {</pre>
          </li>
          <li data-at="tomcat" data-dir="go">
            <p class="route-step__title">同じ URL に掛かるフィルタを集める</p>
            <p>
              続けて、<code>web.xml</code> の <code>&lt;filter-mapping&gt;</code> から <code>/orders</code> に当たるものを
              <strong>書いた順に</strong>集めます。<code>/*</code> の logFilter と、<code>/orders/*</code> の loginFilter。
              これで「logFilter → loginFilter → OrderServlet」という通り道（フィルタチェーン）ができあがります。
            </p>
            <p class="route-step__file">web.xml</p>
<pre class="route-snippet">&lt;filter-mapping&gt;
  &lt;filter-name&gt;logFilter&lt;/filter-name&gt;
  <mark>&lt;url-pattern&gt;/*&lt;/url-pattern&gt;</mark>             ← /orders に当たる (1 番目)
&lt;/filter-mapping&gt;
&lt;filter-mapping&gt;
  &lt;filter-name&gt;loginFilter&lt;/filter-name&gt;
  <mark>&lt;url-pattern&gt;/orders/*&lt;/url-pattern&gt;</mark>      ← /orders に当たる (2 番目)
&lt;/filter-mapping&gt;</pre>
          </li>
          <li data-at="f1" data-dir="go">
            <p class="route-step__title">logFilter（行き）</p>
            <p>
              開始時刻を覚えてから <code>chain.doFilter(...)</code> を呼びます。
              この 1 行が「次へ渡す」という意味で、呼ぶと次のフィルタへ進みます。
              ここから先が全部終わるまで、この行で待っています。
            </p>
            <p class="route-step__file">LogFilter.java</p>
<pre class="route-snippet">long start = System.currentTimeMillis();
try {
    <mark>chain.doFilter(request, response);</mark>   // 次のフィルタ (最後は Servlet) へ
} finally {
    log(uri + " " + status + " " + (System.currentTimeMillis() - start) + "ms");
}</pre>
          </li>
          <li data-at="f2" data-dir="go">
            <p class="route-step__title">loginFilter（行き）</p>
            <p>
              セッションにログイン情報があるかを見ます。あるので <code>chain.doFilter(...)</code> を呼び、Servlet へ進めます。
            </p>
            <p class="route-step__file">LoginFilter.java</p>
<pre class="route-snippet">HttpSession session = req.getSession(false);
if (session == null || session.getAttribute("loginUser") == null) {
    res.sendRedirect(req.getContextPath() + "/login");
    return;
}
<mark>chain.doFilter(request, response);</mark>       // ログイン済みなので通す</pre>
          </li>
          <li data-at="servlet" data-dir="go">
            <p class="route-step__title">service() が doPost を選ぶ</p>
            <p>
              フィルタの先で Tomcat が呼ぶのは <code>service()</code> です。<code>HttpServlet</code> の
              <code>service()</code> がメソッドを見て、POST なので <code>doPost</code> を呼びます。
              <strong><code>doPost</code> を自分で呼ぶ場所は、どこにもありません。</strong>
            </p>
            <p class="route-step__file">order.jsp と OrderServlet.java</p>
<pre class="route-snippet">&lt;form action="${'${ctx}'}/orders" <mark>method="post"</mark>&gt;

protected void <mark>doPost</mark>(HttpServletRequest req, HttpServletResponse res) … {</pre>
          </li>
          <li data-at="servlet" data-dir="go">
            <p class="route-step__title">name で値を取り出し、結果をリクエストに載せる</p>
            <p>
              <code>getParameter</code> の引数は、入力欄の <code>name</code> と同じ文字列です。
              業務処理を呼んで結果を受け取り、JSP に渡したい値を <code>setAttribute</code> でリクエストに載せます。
            </p>
            <p class="route-step__file">OrderServlet.java</p>
<pre class="route-snippet">String code = req.getParameter(<mark>"itemCode"</mark>);     // name="itemCode" の値
String qty  = req.getParameter(<mark>"quantity"</mark>);     // name="quantity" の値
Order order = service.accept(code, qty);
req.setAttribute(<mark>"order"</mark>, order);              // JSP からは ${'${order}'} で見える</pre>
          </li>
          <li data-at="jsp" data-dir="inside" data-packet="forward（サーバの中）">
            <p class="route-step__title">JSP へ forward する</p>
            <p>
              forward はサーバの中の移動で、<strong>ブラウザは何も知りません</strong>。
              だからアドレスバーは <code>/shop/orders</code> のままです。
              フィルタはもう一度は通りません（<code>&lt;dispatcher&gt;</code> を書かなければ、
              フィルタが動くのはブラウザから届いたときだけです）。
            </p>
            <p class="route-step__file">OrderServlet.java</p>
<pre class="route-snippet">req.getRequestDispatcher(<mark>"/WEB-INF/views/order/done.jsp"</mark>)   // URL ではなくファイルの場所
   .forward(req, res);</pre>
          </li>
          <li data-at="jsp" data-dir="inside">
            <p class="route-step__title">JSP が HTML を書き出す</p>
            <p>
              JSP は <code>${'${order.itemName}'}</code> で、さっき <code>setAttribute</code> した値を取り出して HTML に埋め込みます。
              書き出した HTML はまだサーバの中（バッファ）に溜まっていて、ブラウザには届いていません。
            </p>
            <p class="route-step__file">done.jsp</p>
<pre class="route-snippet">&lt;p&gt;<mark>${'${order.itemName}'}</mark> を <mark>${'${order.quantity}'}</mark> 個受け付けました&lt;/p&gt;</pre>
          </li>
          <li data-at="f2" data-dir="back" data-packet="200 OK">
            <p class="route-step__title">loginFilter（帰り）</p>
            <p>
              JSP が終わると forward から戻り、<code>doPost</code> が終わり、
              loginFilter の <code>chain.doFilter(...)</code> の<strong>次の行</strong>に戻ってきます。
              loginFilter は帰りにすることが無いので、そのまま抜けます。
            </p>
          </li>
          <li data-at="f1" data-dir="back">
            <p class="route-step__title">logFilter（帰り）</p>
            <p>
              <code>finally</code> に書いたログ出力がここで動きます。処理時間とステータス（200）が分かるのは、
              全部が終わったこの時点です。
            </p>
            <p class="route-step__file">LogFilter.java</p>
<pre class="route-snippet">} finally {
    <mark>log(uri + " " + status + " " + (System.currentTimeMillis() - start) + "ms");</mark>
}                                          // → POST /shop/orders 200 35ms</pre>
          </li>
          <li data-at="browser" data-dir="back" data-packet="200 OK（HTML）">
            <p class="route-step__title">ブラウザが HTML を表示する</p>
            <p>
              できあがった HTML が送られ、ブラウザが表示します。アドレスバーは <code>/shop/orders</code> のまま。
              ここで再読み込み（F5）すると、<strong>同じ POST がもう一度送られて二重注文になります</strong>。
              これを防ぐのが「場面 3：redirect（PRG）」です。
            </p>
          </li>
        </ol>
      </section>

      <%-- ===================== 場面 2 : フィルタで止まる ===================== --%>
      <section class="route-scenario" data-scenario="blocked" data-label="未ログイン（フィルタで止まる）">
        <h3 class="route-scenario__title">場面 2：ログインしていない（フィルタで止まる）</h3>
        <p class="route-scenario__lead">ログインせずに注文を送ったとき。Servlet には 1 行も届きません。</p>
        <ol class="route-steps">
          <li data-at="browser" data-dir="go" data-packet="POST /shop/orders">
            <p class="route-step__title">同じフォームを送信する</p>
            <p>ブラウザが送るものは場面 1 とまったく同じです。ブラウザはログインしているかどうかを気にしません。</p>
          </li>
          <li data-at="tomcat" data-dir="go">
            <p class="route-step__title">行き先も通り道も、場面 1 と同じ</p>
            <p>
              行き先は <code>OrderServlet</code>、通り道は logFilter → loginFilter。
              <strong>Tomcat も、ログインしているかどうかは知りません。</strong>URL だけで決めています。
            </p>
          </li>
          <li data-at="f1" data-dir="go">
            <p class="route-step__title">logFilter（行き）</p>
            <p>開始時刻を覚えて、次へ渡します。</p>
          </li>
          <li data-at="f2" data-dir="stop" data-skip="servlet jsp" data-packet="302 → /shop/login">
            <p class="route-step__title">loginFilter がここで折り返す</p>
            <p>
              セッションにログイン情報が無いので、<code>sendRedirect</code> で「ログイン画面へ行ってください」と返し、
              <code>return</code> します。<code>chain.doFilter</code> を呼ばないので、
              <strong><code>OrderServlet</code> も JSP も動きません</strong>。
            </p>
            <p class="route-step__file">LoginFilter.java</p>
<pre class="route-snippet">HttpSession session = req.getSession(false);
if (session == null || session.getAttribute("loginUser") == null) {
    <mark>res.sendRedirect(req.getContextPath() + "/login");</mark>
    <mark>return;</mark>                          // chain.doFilter を呼ばずに帰る
}
chain.doFilter(request, response);</pre>
            <p class="small text-muted mb-0">
              <code>return</code> を書き忘れると、リダイレクトを返したあとに <code>chain.doFilter</code> まで進んでしまい、
              弾いたはずの注文が登録されます。
            </p>
          </li>
          <li data-at="f1" data-dir="back" data-skip="servlet jsp">
            <p class="route-step__title">logFilter（帰り）</p>
            <p>
              ログには <code>POST /shop/orders 302</code> が残ります。処理時間がとても短く 302 になっていれば、
              「Servlet まで行かずにフィルタで折り返した」と読めます。
            </p>
          </li>
          <li data-at="browser" data-dir="back" data-skip="servlet jsp" data-packet="302 Found">
            <p class="route-step__title">ブラウザが 302 を受け取る</p>
            <p>
              302 には <code>Location: /shop/login</code> が付いています。ブラウザはこれを見ると、
              利用者が何もしなくても<strong>自動で</strong>その URL へ GET を送り直します。
              POST で送った注文内容は、ここで失われます。
            </p>
<pre class="route-snippet">HTTP/1.1 302 Found
<mark>Location: /shop/login</mark></pre>
          </li>
          <li data-at="browser" data-dir="new" data-packet="GET /shop/login" data-names="servlet=LoginServlet|/login;jsp=login.jsp|WEB-INF/views">
            <p class="route-step__title">新しいリクエストとして、ログイン画面を取りに行く</p>
            <p>ここからは、さっきとは別のリクエストです。アドレスバーも <code>/shop/login</code> に変わります。</p>
          </li>
          <li data-at="tomcat" data-dir="go" data-skip="f2">
            <p class="route-step__title">/login は LoginServlet、フィルタは logFilter だけ</p>
            <p>
              <code>/login</code> は <code>@WebServlet("/login")</code> の <code>LoginServlet</code> に当たります。
              フィルタは <code>/*</code> の logFilter だけで、<code>/orders/*</code> の loginFilter は当たりません。
              <strong>もしログイン画面にも loginFilter を掛けてしまうと、ログイン画面へのリダイレクトが永遠に続きます。</strong>
            </p>
          </li>
          <li data-at="f1" data-dir="go" data-skip="f2">
            <p class="route-step__title">logFilter（行き）</p>
            <p>loginFilter は掛かっていないので、logFilter の次はすぐ Servlet です。</p>
          </li>
          <li data-at="servlet" data-dir="go" data-skip="f2">
            <p class="route-step__title">LoginServlet の doGet</p>
            <p>リダイレクトで来たので GET です。ログイン画面の JSP へ forward します。</p>
          </li>
          <li data-at="jsp" data-dir="inside" data-skip="f2" data-packet="forward（サーバの中）">
            <p class="route-step__title">login.jsp が HTML を書き出す</p>
            <p>ここは場面 1 と同じ流れです。</p>
          </li>
          <li data-at="f1" data-dir="back" data-skip="f2" data-packet="200 OK">
            <p class="route-step__title">logFilter（帰り）</p>
            <p>ログには <code>GET /shop/login 200</code>。1 回の「注文する」で、ログは 2 行になります。</p>
          </li>
          <li data-at="browser" data-dir="back" data-skip="f2" data-packet="200 OK（HTML）">
            <p class="route-step__title">ログイン画面が表示される</p>
            <p>
              利用者から見ると「注文したらログイン画面になった」だけです。
              ログイン後に元の画面へ戻す工夫は「<a href="${ctx}/samples/session/auth-filter">フィルタで未ログインを弾く</a>」にあります。
            </p>
          </li>
        </ol>
      </section>

      <%-- ===================== 場面 3 : PRG ===================== --%>
      <section class="route-scenario" data-scenario="prg" data-label="redirect（PRG）">
        <h3 class="route-scenario__title">場面 3：登録したら redirect する（PRG）</h3>
        <p class="route-scenario__lead">
          実務ではこちらが基本形です。POST を受け付けたら画面を返さず、結果を見る URL へ移ってもらいます（Post → Redirect → Get）。
        </p>
        <ol class="route-steps">
          <li data-at="browser" data-dir="go" data-packet="POST /shop/orders">
            <p class="route-step__title">フォームを送信する</p>
            <p>ここまでは場面 1 と同じです。</p>
          </li>
          <li data-at="tomcat" data-dir="go">
            <p class="route-step__title">OrderServlet と 2 つのフィルタに決まる</p>
            <p>行き先は <code>@WebServlet("/orders")</code>、通り道は logFilter → loginFilter です。</p>
          </li>
          <li data-at="f1 f2" data-dir="go">
            <p class="route-step__title">2 つのフィルタを行きで通る</p>
            <p>どちらも <code>chain.doFilter(...)</code> を呼んで、先へ渡します。</p>
          </li>
          <li data-at="servlet" data-dir="stop" data-skip="jsp" data-packet="302 → /shop/orders/done?id=123">
            <p class="route-step__title">doPost は登録だけして、行き先の URL を返す</p>
            <p>
              登録が済んだら JSP へ forward せずに、<code>sendRedirect</code> で「結果はこちらの URL で見てください」と返します。
              <strong>JSP には行きません。</strong>
            </p>
            <p class="route-step__file">OrderServlet.java</p>
<pre class="route-snippet">long id = service.accept(code, qty);
<mark>res.sendRedirect(req.getContextPath() + "/orders/done?id=" + id);</mark>
// sendRedirect のあとには何も書かない (画面を書き出してはいけない)</pre>
          </li>
          <li data-at="f2 f1" data-dir="back" data-skip="jsp">
            <p class="route-step__title">2 つのフィルタを帰りで通る</p>
            <p>logFilter のログには <code>POST /shop/orders 302</code> が残ります。</p>
          </li>
          <li data-at="browser" data-dir="back" data-skip="jsp" data-packet="302 Found">
            <p class="route-step__title">ブラウザが Location の URL へ移る</p>
            <p>ブラウザは 302 を受け取ると、自動で <code>Location</code> の URL へ GET を送り直します。</p>
<pre class="route-snippet">HTTP/1.1 302 Found
<mark>Location: /shop/orders/done?id=123</mark></pre>
          </li>
          <li data-at="browser" data-dir="new" data-packet="GET /shop/orders/done?id=123" data-names="servlet=OrderDoneServlet|/orders/done">
            <p class="route-step__title">結果の URL を GET で取りに行く</p>
            <p>アドレスバーが <code>/shop/orders/done?id=123</code> に変わります。ここからは別のリクエストです。</p>
          </li>
          <li data-at="tomcat" data-dir="go">
            <p class="route-step__title">/orders/done は別の Servlet</p>
            <p>
              <code>/orders/done</code> は <code>@WebServlet("/orders")</code> には当たりません。
              <strong>完全一致は 1 文字でも違えば別物</strong>です。<code>@WebServlet("/orders/done")</code> の
              <code>OrderDoneServlet</code> が選ばれます。フィルタは <code>/orders/*</code> にも当たるので、また 2 つとも通ります。
              なお、<code>?id=123</code>（クエリ文字列）は行き先選びには使われません。
            </p>
            <p class="route-step__file">OrderDoneServlet.java</p>
<pre class="route-snippet"><mark>@WebServlet("/orders/done")</mark>
public class OrderDoneServlet extends HttpServlet {</pre>
          </li>
          <li data-at="f1 f2" data-dir="go">
            <p class="route-step__title">2 つのフィルタを行きで通る</p>
            <p>新しいリクエストなので、フィルタもまた最初から通ります。</p>
          </li>
          <li data-at="servlet" data-dir="go">
            <p class="route-step__title">doGet が DB から読み直して forward</p>
            <p>
              redirect をはさんだので、さっき <code>setAttribute</code> した値は残っていません（別のリクエストだから）。
              URL で受け取った <code>id</code> を使って、DB から読み直します。
            </p>
            <p class="route-step__file">OrderDoneServlet.java</p>
<pre class="route-snippet">protected void <mark>doGet</mark>(HttpServletRequest req, HttpServletResponse res) … {
    Order order = service.find(req.getParameter(<mark>"id"</mark>));
    req.setAttribute("order", order);
    req.getRequestDispatcher("/WEB-INF/views/order/done.jsp").forward(req, res);
}</pre>
          </li>
          <li data-at="jsp" data-dir="inside" data-packet="forward（サーバの中）">
            <p class="route-step__title">done.jsp が HTML を書き出す</p>
            <p>使う JSP は場面 1 と同じです。違うのは、そこへ来るまでの道だけです。</p>
          </li>
          <li data-at="f2 f1" data-dir="back" data-packet="200 OK">
            <p class="route-step__title">2 つのフィルタを帰りで通る</p>
            <p>ログには <code>GET /shop/orders/done?id=123 200</code>。</p>
          </li>
          <li data-at="browser" data-dir="back" data-packet="200 OK（HTML）">
            <p class="route-step__title">結果の画面が表示される</p>
            <p>
              ここで再読み込みしても、送られるのは <code>GET /shop/orders/done?id=123</code> だけです。
              <strong>二重注文になりません</strong>。結果の画面をブックマークすることもできます。
              forward との違いは「<a href="${ctx}/samples/basic/forward-redirect">forward と redirect の違い</a>」で実際に比べられます。
            </p>
          </li>
        </ol>
      </section>

      <%-- ===================== 場面 4 : fetch ===================== --%>
      <section class="route-scenario" data-scenario="fetch" data-label="JavaScript（fetch）"
               data-skip="f2 jsp" data-names="servlet=ItemApiServlet|/api/items;jsp=（使わない）|">
        <h3 class="route-scenario__title">場面 4：JavaScript から呼ぶ（fetch）</h3>
        <p class="route-scenario__lead">
          画面を切り替えずに、商品コードから商品名だけを取ってくるとき。
          呼び出し元が form から JavaScript に変わるだけで、Tomcat から先の決まりは同じです。
        </p>
        <ol class="route-steps">
          <li data-at="browser" data-dir="go" data-packet="GET /shop/api/items?code=A-01">
            <p class="route-step__title">JavaScript が URL を組み立てて送る</p>
            <p>
              商品コード欄から離れたとき、JavaScript が <code>fetch</code> で問い合わせます。
              URL を作るのが HTML の属性から JavaScript に変わっただけで、送るものは「URL とメソッドと値」のままです。
            </p>
            <p class="route-step__file">order.jsp の中の JavaScript（<code>${'${ctx}'}</code> はサーバ側で <code>/shop</code> になる）</p>
<pre class="route-snippet">var apiUrl = '${'${ctx}'}/api/items';
codeInput.addEventListener('change', function () {
    <mark>fetch(apiUrl + '?code=' + encodeURIComponent(codeInput.value))</mark>
        .then(function (res) { return res.json(); })
        .then(function (item) { nameLabel.textContent = item.name; });
});</pre>
          </li>
          <li data-at="tomcat" data-dir="go">
            <p class="route-step__title">/api/items は ItemApiServlet、フィルタは logFilter だけ</p>
            <p>
              選び方は form のときとまったく同じです。<code>/api/items</code> は <code>/orders/*</code> に当たらないので、
              loginFilter は通りません。
            </p>
            <p class="route-step__file">ItemApiServlet.java</p>
<pre class="route-snippet"><mark>@WebServlet("/api/items")</mark>
public class ItemApiServlet extends HttpServlet {</pre>
          </li>
          <li data-at="f1" data-dir="go">
            <p class="route-step__title">logFilter（行き）</p>
            <p><code>/*</code> なので、画面でも API でも同じように通ります。</p>
          </li>
          <li data-at="servlet" data-dir="go">
            <p class="route-step__title">doGet が JSON を直接書く</p>
            <p>
              <code>fetch</code> のメソッドを指定しなければ GET なので <code>doGet</code> です。
              返すのは画面ではなくデータなので、<strong>JSP へは forward せず</strong>、JSON を自分で書き出します。
            </p>
            <p class="route-step__file">ItemApiServlet.java</p>
<pre class="route-snippet">protected void doGet(HttpServletRequest req, HttpServletResponse res) … {
    Item item = service.find(req.getParameter(<mark>"code"</mark>));     // '?code=' の code
    <mark>res.setContentType("application/json; charset=UTF-8");</mark>
    <mark>res.getWriter().write(toJson(item));</mark>                     // JSP は使わない
}</pre>
          </li>
          <li data-at="f1" data-dir="back" data-packet="200 OK（JSON）">
            <p class="route-step__title">logFilter（帰り）</p>
            <p>ログには <code>GET /shop/api/items?code=A-01 200</code>。画面の遷移と同じように 1 行残ります。</p>
          </li>
          <li data-at="browser" data-dir="back">
            <p class="route-step__title">JavaScript が JSON を受け取り、一部だけ書き換える</p>
            <p>
              アドレスバーも画面全体も変わりません。変わるのは商品名の欄だけです。
            </p>
            <p class="small text-muted mb-0">
              もしこの API に loginFilter を掛けていて、ログインが切れていたら？
              フィルタがログイン画面へのリダイレクトを返すと、<code>fetch</code> はそれに自動でついて行き、
              <strong>ログイン画面の HTML を JSON として読もうとして失敗</strong>します。
              API には 401 を返し分ける話は「<a href="${ctx}/samples/session/auth-filter">フィルタで未ログインを弾く</a>」にあります。
            </p>
          </li>
        </ol>
      </section>

      <%-- ===================== 場面 5 : 404 ===================== --%>
      <section class="route-scenario" data-scenario="notfound" data-label="URL の間違い（404）"
               data-skip="f2" data-names="servlet=default|/ (既定);jsp=404.jsp|error-page">
        <h3 class="route-scenario__title">場面 5：action の URL を書き間違えた（404）</h3>
        <p class="route-scenario__lead">
          <code>action="${'${ctx}'}/order"</code> と、s を 1 文字書き忘れたとき。
        </p>
        <ol class="route-steps">
          <li data-at="browser" data-dir="go" data-packet="POST /shop/order">
            <p class="route-step__title">間違った URL のまま送られる</p>
            <p>ブラウザは URL が正しいかどうかを知らないので、書いてあるとおりに送ります。</p>
<pre class="route-snippet">&lt;form action="${'${ctx}'}<mark>/order</mark>" method="post"&gt;    ← s が抜けている</pre>
          </li>
          <li data-at="tomcat" data-dir="go">
            <p class="route-step__title">どの url-pattern にも当たらない</p>
            <p>
              <code>/order</code> と完全一致する url-pattern も、当たる前方一致（<code>/xxx/*</code>）も拡張子（<code>*.do</code>）もありません。
              最後の受け皿である <code>/</code> の Servlet（Tomcat が最初から持っている <strong>default</strong>。CSS や画像を返している係）が受け取ります。
              <strong>1 文字違うだけで、OrderServlet とは何の関係もない URL になります。</strong>
            </p>
          </li>
          <li data-at="f1" data-dir="go">
            <p class="route-step__title">logFilter は通る</p>
            <p>
              フィルタは URL だけで決まるので、<strong>行き先の無い URL でも <code>/*</code> のフィルタは通ります</strong>。
              アクセスログに 404 が残るのはこのおかげです。
            </p>
          </li>
          <li data-at="servlet" data-dir="stop" data-skip="jsp" data-packet="404 Not Found">
            <p class="route-step__title">default Servlet が「無い」と返す</p>
            <p>
              <code>/order</code> という名前のファイルを探し、見つからないので 404 にします。
              <code>OrderServlet</code> には何も届かないので、<strong>OrderServlet にブレークポイントを置いても止まりません</strong>。
            </p>
          </li>
          <li data-at="jsp" data-dir="inside">
            <p class="route-step__title">error-page の画面に差し替える</p>
            <p>
              <code>web.xml</code> に 404 用の画面を登録してあれば、Tomcat がその JSP に差し替えます
              （転送なので、アドレスバーは <code>/shop/order</code> のまま）。登録が無ければ Tomcat 既定の素っ気ない画面になります。
            </p>
            <p class="route-step__file">web.xml（このサイトも同じ書き方をしています）</p>
<pre class="route-snippet">&lt;error-page&gt;
  <mark>&lt;error-code&gt;404&lt;/error-code&gt;</mark>
  &lt;location&gt;/WEB-INF/views/error/404.jsp&lt;/location&gt;
&lt;/error-page&gt;</pre>
          </li>
          <li data-at="f1" data-dir="back">
            <p class="route-step__title">logFilter（帰り）</p>
            <p>ログには <code>POST /shop/order 404</code>。<strong>ログに出ている URL こそが、実際に送られた URL</strong>です。</p>
          </li>
          <li data-at="browser" data-dir="back" data-packet="404 Not Found（HTML）">
            <p class="route-step__title">404 の画面が出る</p>
            <p>
              調べるときは、ブラウザの開発者ツール（F12）の <strong>Network</strong> タブで実際に送られた URL を見て、
              <code>@WebServlet</code> の文字列と 1 文字ずつ比べます。コードを読んで「合っているはず」と考えるより確実です。
            </p>
          </li>
        </ol>
      </section>

    </div>
  </div>

  <h2>Tomcat が行き先を決める順番</h2>
  <p>
    流れ図の「Tomcat」の箱の中でしていることを、順番に並べるとこうなります。
    <strong>使うのは URL とメソッドだけ</strong>で、画面のファイル名や Servlet のクラス名は出てきません。
  </p>
  <div class="table-responsive">
    <table class="table table-sm table-bordered doc-table">
      <thead>
        <tr><th style="width: 3rem;">順</th><th style="width: 9rem;">見るもの</th><th style="width: 9rem;">例</th><th>決まること</th><th style="width: 13rem;">書いてある場所</th></tr>
      </thead>
      <tbody>
        <tr><td>1</td><td>先頭のパス</td><td><code>/shop</code></td>
            <td>どのアプリか（コンテキストパス）</td><td>配備先（WAR の名前など）</td></tr>
        <tr><td>2</td><td>残りのパス</td><td><code>/orders/done</code></td>
            <td>どの Servlet か。<strong>当たるものが複数あっても 1 つだけ</strong></td>
            <td><code>@WebServlet</code> / <code>web.xml</code> の <code>&lt;servlet-mapping&gt;</code></td></tr>
        <tr><td>3</td><td>同じく残りのパス</td><td><code>/orders/done</code></td>
            <td>どのフィルタを通るか。<strong>当たったものは全部</strong>、書いた順に</td>
            <td><code>web.xml</code> の <code>&lt;filter-mapping&gt;</code> / <code>@WebFilter</code></td></tr>
        <tr><td>4</td><td>HTTP メソッド</td><td><code>POST</code></td>
            <td><code>doGet</code> / <code>doPost</code> のどれを呼ぶか</td>
            <td>画面の <code>method</code>（リンクなら必ず GET）</td></tr>
        <tr class="table-light"><td>—</td><td>クエリ文字列</td><td><code>?id=123</code></td>
            <td>行き先には関係しない</td><td><code>getParameter</code> で読むだけ</td></tr>
      </tbody>
    </table>
  </div>
  <p>
    2 の「1 つだけ」の選び方（完全一致 → いちばん長い前方一致 → 拡張子 → 既定）は
    「<a href="${ctx}/samples/basic/url-mapping">URL と Servlet の対応づけ</a>」で、
    3 の順番と、forward のときにフィルタが動かない理由（<code>&lt;dispatcher&gt;</code>）は
    「<a href="${ctx}/samples/advanced/filter">フィルタで共通処理をはさむ</a>」で、実際に叩いて確かめられます。
  </p>

  <div class="topic-callout">
    <p class="topic-callout__title">Servlet は 1 つ、フィルタは全部</p>
    <p class="mb-0">
      URL に当たる Servlet がいくつあっても、呼ばれるのは<strong>いちばん強い 1 つだけ</strong>です。
      フィルタは<strong>当たったものが全部</strong>、順に呼ばれます。
      「Servlet を追加したのに呼ばれない」なら前者（もっと強い url-pattern が無いか）、
      「何もしていないのに弾かれる・ヘッダが付く」なら後者（どのフィルタが掛かっているか）を疑います。
    </p>
  </div>

  <h2>画面から Servlet を呼ぶ書き方</h2>
  <p>
    form 以外にも、ブラウザがリクエストを送るきっかけはいくつもあります。
    どれも行き先を決めるのは URL で、呼ばれるメソッドを決めるのは HTTP メソッドです。
  </p>
  <div class="table-responsive">
    <table class="table table-sm table-bordered doc-table">
      <thead>
        <tr><th style="width: 19rem;">画面側の書き方</th><th style="width: 8rem;">呼ばれるのは</th><th>メモ</th></tr>
      </thead>
      <tbody>
        <tr><td><code>&lt;form action="${'${ctx}'}/orders" method="post"&gt;</code></td><td><code>doPost</code></td>
            <td>登録・更新・削除はこれ。値はリクエストの本文に入る</td></tr>
        <tr><td><code>&lt;form action="${'${ctx}'}/orders"&gt;</code>（method 省略）</td><td><code>doGet</code></td>
            <td>値が <code>?itemCode=…</code> として URL に付く。検索フォーム向き</td></tr>
        <tr><td><code>&lt;a href="${'${ctx}'}/orders?id=10"&gt;</code></td><td><code>doGet</code></td>
            <td>リンクは必ず GET。消す・変えるといった操作をリンクにしない</td></tr>
        <tr><td><code>&lt;button formaction="${'${ctx}'}/orders/delete"&gt;</code></td><td>送り先の <code>doPost</code></td>
            <td>このボタンで送るときだけ送り先が変わる。「保存」「削除」で行き先を分けたいとき</td></tr>
        <tr><td><code>fetch('${'${ctx}'}/api/items?code=' + code)</code></td><td><code>doGet</code></td>
            <td><code>{ method: 'POST' }</code> を渡せば <code>doPost</code>。画面は切り替わらない</td></tr>
        <tr><td><code>location.href = '${'${ctx}'}/orders';</code></td><td><code>doGet</code></td>
            <td>JavaScript からの画面移動。リンクと同じ</td></tr>
        <tr><td><code>&lt;img src&gt;</code> <code>&lt;link href&gt;</code> <code>&lt;script src&gt;</code></td><td>多くは既定の Servlet</td>
            <td>画像や CSS も 1 本ずつリクエストになる。<code>/*</code> のフィルタも通る</td></tr>
        <tr class="table-info"><td>Servlet の <code>response.sendRedirect(...)</code></td><td>移動先の <code>doGet</code></td>
            <td>サーバは「次はここへ」と返すだけ。送り直すのはブラウザ</td></tr>
        <tr class="table-info"><td>Servlet の <code>forward(...)</code> / <code>&lt;jsp:include&gt;</code></td><td>—</td>
            <td>ブラウザを通らないサーバの中の移動。URL もメソッドも変わらない</td></tr>
      </tbody>
    </table>
  </div>

  <div class="topic-callout topic-callout--warn">
    <p class="topic-callout__title">action を省略・相対パスで書いたときの基準は「アドレスバーの URL」</p>
    <p>
      <code>&lt;form method="post"&gt;</code> のように action を省略すると、送り先は<strong>いまアドレスバーに出ている URL</strong>になります。
      forward で表示している JSP の場所（<code>/WEB-INF/views/…</code>）ではありません。
      <code>action="orders"</code> のような相対パスも、アドレスバーの URL のディレクトリが基準です。
    </p>
    <p class="mb-0">
      入力画面と受付を同じ URL にしていれば省略しても動きますが、URL を整理したとたんに壊れます。
      <strong>action は <code>${'${ctx}'}</code> から書く</strong>と決めておくのが安全です
      （「<a href="${ctx}/samples/basic/context-path">コンテキストパスと相対パス</a>」）。
    </p>
  </div>

  <h2>既存のコードで逆引きする</h2>
  <p>
    人が書いたアプリを直すときは、たいてい「この画面のこのボタンは、どこで処理しているのか」から始まります。
    手順は決まっています。
  </p>

  <h3>画面から Servlet を探す</h3>
  <ol>
    <li>
      <strong>送り先の URL を確かめる</strong> …
      <code>action</code> / <code>href</code> / <code>fetch</code> の文字列から <code>${'${ctx}'}</code> と <code>?</code> から後ろを外します。
      JavaScript で組み立てているときや自信が無いときは、開発者ツール（F12）の <strong>Network</strong> タブで、
      実際に送られた URL とメソッドを見るのが確実です。
    </li>
    <li>
      <strong>その URL で全文検索する</strong> …
      <code>@WebServlet</code> と <code>web.xml</code> の <code>&lt;url-pattern&gt;</code> が見つかれば、それが受け手です。
      URL が定数になっているコード（<code>static final String PATH = "/orders";</code>）では、定数の定義が見つかるので、
      <strong>その定数名でもう一度検索</strong>します。
    </li>
    <li>
      <strong>見つからなければ短くして探す</strong> …
      前方一致（<code>/orders/*</code>、<code>/*</code>）や拡張子（<code>*.do</code>）で受けている Servlet があるかもしれません。
      そうした Servlet は中で <code>getPathInfo()</code> を見て、さらに処理を振り分けています。
    </li>
    <li>
      <strong>メソッドを開く</strong> … POST なら <code>doPost</code>、GET なら <code>doGet</code>。
      古いコードでは両方から同じ <code>processRequest</code> を呼んでいることもあります。
    </li>
    <li>
      <strong>フィルタを並べる</strong> … <code>web.xml</code> の <code>&lt;filter-mapping&gt;</code> と
      <code>@WebFilter</code> を検索し、その URL に当たるものを順に並べます。<strong>画面と Servlet をいくら読んでも、フィルタは出てきません。</strong>
    </li>
  </ol>

  <h3>Servlet から、呼んでいる画面を探す</h3>
  <ul>
    <li><code>@WebServlet</code> に書かれた URL（<code>/orders</code>）で、JSP と JavaScript を検索します。<code>${'${ctx}'}/orders</code> の形で見つかります</li>
    <li>前方一致の Servlet は、画面側に URL の一部しか書かれていないことがあるので、先頭の部分で検索します</li>
    <li>
      検索で見つからない呼び出し元もあります（ブックマーク、メールの中のリンク、別システムからの呼び出し）。
      「どこからも呼ばれていない」と判断して消す前に、<strong>アクセスログで本当に来ていないか</strong>を確かめます
    </li>
  </ul>

  <h2>このサイトのソースで追ってみる</h2>
  <p>
    「<a href="${ctx}/samples/basic/forward-redirect">forward と redirect の違い</a>」のサンプルが、ここまでの形そのままでできています。
    ソースコードタブを開いて、次の対応を探してみてください。
  </p>
  <div class="table-responsive">
    <table class="table table-sm table-bordered doc-table">
      <thead>
        <tr><th style="width: 8rem;">つなぎ目</th><th>画面側（<code>forward-redirect.jsp</code>）</th><th>Servlet 側（<code>ForwardRedirectServlet.java</code>）</th></tr>
      </thead>
      <tbody>
        <tr><td>URL</td>
            <td><code>action="${'${ctx}'}/samples/basic/forward-redirect"</code></td>
            <td><code>@WebServlet(urlPatterns = {SAMPLE_PATH})</code> と、定数 <code>SAMPLE_PATH = "/samples/basic/forward-redirect"</code>。URL で検索すると定数のほうが見つかる例</td></tr>
        <tr><td>メソッド</td>
            <td><code>method="post"</code></td>
            <td><code>doPost(...)</code>。同じ URL の <code>doGet</code> はサンプル画面そのものを出している</td></tr>
        <tr><td>name</td>
            <td><code>name="name"</code> と、2 つのボタンの <code>name="mode" value="forward"</code> / <code>value="redirect"</code></td>
            <td><code>getParameter("name")</code> / <code>getParameter("mode")</code>。押されたボタンの name=value だけが送られるので、mode で処理を分けられる</td></tr>
        <tr><td>属性名</td>
            <td><code>${'${orderName}'}</code>（<code>forward-redirect-goal.jsp</code>）</td>
            <td><code>setAttribute("orderName", name)</code></td></tr>
        <tr><td>forward 先</td>
            <td><code>forward-redirect-goal.jsp</code></td>
            <td><code>GOAL_VIEW = "/WEB-INF/views/samples/basic/forward-redirect-goal.jsp"</code></td></tr>
        <tr><td>フィルタ</td>
            <td colspan="2">
              この URL に掛かるフィルタはありません。掛かっている例は「<a href="${ctx}/samples/session/auth-filter">フィルタで未ログインを弾く</a>」で、
              <code>web.xml</code> の <code>authenticationFilter</code> が <code>/samples/session/auth-filter/member</code> などに掛かっています
            </td></tr>
      </tbody>
    </table>
  </div>

  <h2>つながらないときは、症状から切れた所を探す</h2>
  <div class="table-responsive">
    <table class="table table-sm table-bordered doc-table">
      <thead><tr><th style="width: 16rem;">見えている症状</th><th style="width: 9rem;">切れているところ</th><th>確かめること</th></tr></thead>
      <tbody>
        <tr><td>404（どの Servlet にも届かない）</td><td>1 URL / 7 <code>${'${ctx}'}</code></td>
            <td>Network タブの実際の URL と <code>@WebServlet</code> を 1 文字ずつ比べる。<code>${'${ctx}'}</code> の付け忘れ、相対パス</td></tr>
        <tr><td>404（Servlet には届いている）</td><td>6 forward 先</td>
            <td>forward のパスが <code>/WEB-INF/…</code> から書いてあるか。ファイル名の綴り</td></tr>
        <tr><td>405 Method Not Allowed</td><td>2・3 メソッド</td>
            <td>form の <code>method</code> と、Servlet に <code>doPost</code> / <code>doGet</code> が書いてあるか</td></tr>
        <tr><td>押しても何も起きない・入力画面に戻る</td><td>2 method の書き忘れ</td>
            <td>アドレスバーに <code>?itemCode=…</code> が付いていないか（GET で送られている）</td></tr>
        <tr><td><code>getParameter</code> が <code>null</code></td><td>4 name</td>
            <td><code>name</code> 属性の綴り（<code>id</code> ではない）。<code>disabled</code> の入力欄は送られない</td></tr>
        <tr><td>画面は出るが値が空欄</td><td>5 属性名</td>
            <td><code>setAttribute</code> の名前と <code>${'${…}'}</code> の名前。redirect していないか（redirect するとリクエストの値は消える）</td></tr>
        <tr><td>ログイン画面に飛ばされる・403</td><td>8 フィルタ</td>
            <td>その URL に当たる <code>&lt;filter-mapping&gt;</code> と <code>@WebFilter</code></td></tr>
        <tr><td>思っていない Servlet が答える</td><td>1 URL（優先順位）</td>
            <td>もっと強い url-pattern（完全一致・より長い前方一致）が無いか</td></tr>
        <tr><td>Servlet にログを仕込んでも何も出ない</td><td>Servlet より手前</td>
            <td>Servlet まで届いていない。アクセスログで URL とステータスを見て、URL かフィルタかを切り分ける</td></tr>
      </tbody>
    </table>
  </div>

  <div class="topic-callout">
    <p class="topic-callout__title">覚えておくこと</p>
    <ul class="mb-0">
      <li>画面に書くのは URL（住所）だけ。どのクラスが受けるかは、Servlet 側の url-pattern が決める</li>
      <li>つなぎ目はどれも「同じ文字列を 2 か所に書く」こと。1 文字ずれてもビルドは通り、動かして初めて分かる</li>
      <li>URL はブラウザが使うので <code>${'${ctx}'}</code> を付ける。forward 先はサーバの中の場所なので付けない</li>
      <li>フィルタは画面にも Servlet にも書かれていない。<code>web.xml</code> と <code>@WebFilter</code> を見に行く</li>
      <li>迷ったら Network タブとアクセスログ。<strong>実際に送られた URL</strong>から追う</li>
    </ul>
  </div>

  </jsp:body>
</t:topic>
