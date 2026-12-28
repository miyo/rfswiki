# FSWiki セットアップ手順

`http://<ホスト名>:8080/fswiki/wiki.cgi` でFSWiki 3.6.5を公開する手順です。lighttpdを一般ユーザー権限で動かします。

Ruby版（移植中。`core` と `admin` 以外のプラグインは未移植）も、同じlighttpdから `http://<ホスト名>:8080/wiki.cgi` で公開します。

## 前提

- Debian系Linux、lighttpd 1.4.69、Perl 5.36（CGIモジュール入り）、Ruby 3.1（`/usr/bin/ruby`）、git、iconv、curl
- ユーザーは `agent`、設置先は `/home/agent/fswiki-server`（変える場合は、以下のパスをすべて置き換える）
- ポート8080が空いていること（変える場合は、`lighttpd.conf` の `server.port` とURLのポート番号を合わせて変更する）
- `/workspace/fswiki`（サブモジュール）は参照用なので変更せず、コピーを使う。空の場合は先に取得する

  ```sh
  git -C /workspace submodule update --init
  ```

## 1. ファイルの配置

```sh
B=/home/agent/fswiki-server
mkdir -p $B/htdocs/fswiki $B/run $B/logs
git -C /workspace/fswiki archive HEAD | tar -x -C $B/htdocs/fswiki
sh $B/htdocs/fswiki/setup.sh $B/htdocs/fswiki
```

`setup.sh` は、`backup`、`attach`、`pdf`、`log` の作成とパーミッションの設定を行う。

## 2. footer.tmpl の文字コード修正

FSWikiはEUC-JPで出力するが、`footer.tmpl` だけUTF-8なので変換する。実行は1回だけ。

```sh
F=/home/agent/fswiki-server/htdocs/fswiki/tmpl/footer.tmpl
iconv -f utf-8 -t euc-jp $F > $F.new && mv $F.new $F
```

## 3. lighttpd の設定

lighttpdは `.htaccess` を解釈しないため、公開対象を、Perl版とRuby版それぞれの `wiki.cgi` と `theme/` だけに絞る。

Ruby版はコピーせず、`alias.url` で `/workspace` の `wiki.cgi` と `theme/` を直接参照する。`/workspace` のファイルを編集すると、再起動なしで反映される。`/workspace` のほかのファイルは公開されない。CSSや画像を追加する場合は、`alias.url` と `url.access-deny` の条件に公開するパスを加える。

```sh
cat > /home/agent/fswiki-server/lighttpd.conf <<'EOF'
# FSWiki: http://<host>:8080/fswiki/wiki.cgi
var.base = "/home/agent/fswiki-server"

server.modules = ( "mod_access", "mod_alias", "mod_cgi" )
server.port          = 8080
server.document-root = var.base + "/htdocs"
server.pid-file      = var.base + "/run/lighttpd.pid"
server.errorlog      = var.base + "/logs/error.log"
server.upload-dirs   = ( var.base + "/run" )

include_shell "/usr/share/lighttpd/create-mime.conf.pl"

# Page names in URLs are EUC-JP, which lighttpd rejects (400) by default
server.http-parseopts = ( "url-invalid-utf8-reject" => "disable" )

# Ruby version: http://<host>:8080/wiki.cgi
alias.url = (
    "/wiki.cgi" => "/workspace/wiki.cgi",
    "/theme/"   => "/workspace/theme/"
)

# Only each wiki.cgi (plus PATH_INFO for WikiFarm) and theme/ are public;
# data, config, log, lib etc. must never be served.
$HTTP["url"] !~ "^/(fswiki/)?(wiki\.cgi(/|$)|theme/)" {
    url.access-deny = ( "" )
}
$HTTP["url"] =~ "^/fswiki/wiki\.cgi(/|$)" {
    cgi.assign = ( "/wiki.cgi" => "/usr/bin/perl" )
}
$HTTP["url"] =~ "^/wiki\.cgi(/|$)" {
    cgi.assign = ( "/wiki.cgi" => "/usr/bin/ruby" )
}
EOF
```

Ruby版が実行時に使うディレクトリとユーザ情報のファイルは、Gitの管理対象外なので作成しておく（`cp -n` は、既存のファイルを上書きしない）。

```sh
mkdir -p /workspace/log /workspace/backup /workspace/attach /workspace/pdf
cp -n /workspace/config/user.dat.sample /workspace/config/user.dat
```

Ruby版の管理者の初期値は `admin` / `admin`。起動したらログインし、「パスワードの変更」ですぐに変更する。

## 4. 起動・停止スクリプト

```sh
cat > /home/agent/fswiki-server/start.sh <<'EOF'
#!/bin/sh
B=/home/agent/fswiki-server
# A failed second start would delete the running server's pid file.
if [ -s "$B/run/lighttpd.pid" ] && kill -0 "$(cat "$B/run/lighttpd.pid")" 2>/dev/null; then
  echo "already running (pid $(cat "$B/run/lighttpd.pid"))"
  exit 0
fi
exec /usr/sbin/lighttpd -f "$B/lighttpd.conf"
EOF

cat > /home/agent/fswiki-server/stop.sh <<'EOF'
#!/bin/sh
kill "$(cat /home/agent/fswiki-server/run/lighttpd.pid)"
EOF

chmod +x /home/agent/fswiki-server/start.sh /home/agent/fswiki-server/stop.sh
```

## 5. 起動

```sh
lighttpd -tt -f /home/agent/fswiki-server/lighttpd.conf   # 設定の検査
/home/agent/fswiki-server/start.sh
```

停止は `/home/agent/fswiki-server/stop.sh`。自動起動はしないので、コンテナやマシンの再起動後は `start.sh` を実行する。

## 6. 動作確認

```sh
H=http://$(hostname):8080
for u in fswiki/wiki.cgi fswiki/theme/default/default.css theme/default/default.css \
         fswiki/config/user.dat fswiki/data/FrontPage.wiki fswiki/setup.dat \
         config/user.dat data/FrontPage.wiki setup.dat LICENSE wiki.cgi; do
  curl -s -o /dev/null -w "%{http_code} $u\n" $H/$u
done
```

最初の3つと最後の `wiki.cgi`（Ruby版）が200、残りが403なら正常。

## 7. 初期設定（必須）

1. `admin` / `admin` でログインし、**管理者パスワードを変更する**。
2. 初期設定ではログインなしで誰でも編集できる。制限する場合は、管理画面の「環境設定」で変更する。

## 運用メモ

- **コンテナの外からのアクセス:** ホスト側でポート8080の公開が必要（Dockerなら `-p 8080:8080`）。
- **バックアップ対象:** `/home/agent/fswiki-server/htdocs/fswiki` の `data`、`attach`、`config`。
- **エラーログ:** `/home/agent/fswiki-server/logs/error.log`
- **`Address already in use` で起動できない:** すでに起動していないか確認する。lighttpdを直接二重起動すると、失敗した側が動作中のPIDファイルを消し、`stop.sh` が効かなくなる。必ず `start.sh` を使う。
