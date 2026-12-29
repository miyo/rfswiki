# Ruby FreeStyle Wiki

Ruby FreeStyle Wikiは、Perlで書かれたWikiクローン [FreeStyle Wiki](https://github.com/FreeStyleWiki/fswiki)（FSWiki）をRubyで実装したバージョンです。FSWiki 3.6.5をもとに移植しています。

現在のバージョンは 0.0.1 です。FSWikiの標準のプラグインは、すべて移植済みです。

## 特徴

- 機能がプラグインとしてモジュール化されていて、拡張しやすい
- データベースを使わず、CGIとRubyが動作するサーバに設置できる
- 全ページ共通のヘッダ、フッタ、サイドバーを表示できる
- キーワードによる自動リンク機能がある
- [tDiary](http://www.tdiary.org) のテーマを使える
- 簡単なユーザ認証機能と、ページごとの参照権限、凍結機能がある
- 1つの設置で複数のWikiを運用できる（WikiFarm）
- ページや設定のファイルは、Perl版と同じ形式（EUC-JP）

### プラグイン

- **初期設定で有効:** `access`、`admin`、`attach`、`bbs`、`bugtrack`、`calendar`、`category`、`comment`、`core`、`footnote`、`google`、`info`、`recent`、`rss`、`search`、`todo`、`vote`
- **管理画面の「プラグイン設定」で有効にできる:** `amazon`、`diary`、`editlog`、`format`、`loginstate`、`pdf`、`rename`

Perl版のプラグイン（`.pm`）は、そのままでは動作しません。

## オリジナルとの違い

オリジナル（Perl版FSWiki 3.6.5）との機能や動作の違いは、[CHANGES.md](CHANGES.md) にまとめています。未対応の機能のほか、セキュリティ、管理画面、ページの編集と履歴、表示などの変更点を載せています。

## 必要なもの

- Ruby 3.1（標準添付のライブラリだけを使用）
- CGIが動作するWebサーバ（手順書ではlighttpd 1.4を使用）

## セットアップ

1. リポジトリを取得します。

   ```sh
   git clone https://github.com/miyo/rfswiki.git
   cd rfswiki
   ```

2. 実行時に使うディレクトリと、ユーザ情報のファイルを作成します。

   ```sh
   mkdir -p log backup attach pdf
   cp -n config/user.dat.sample config/user.dat
   ```

   `log`、`backup`、`attach`、`pdf`、`data`、`config` は、CGIを実行するユーザが書き込めるようにしてください。

3. Webサーバで `wiki.cgi` をCGIとして実行できるように設定します。lighttpdの設定例は [fswiki-setup.md](fswiki-setup.md) にあります（Perl版も同時に公開する手順です）。

4. ブラウザで `wiki.cgi` を開き、`admin` / `admin` でログインして、**すぐに管理者のパスワードを変更します**。

> [!WARNING]
> - 公開するのは `wiki.cgi` と `theme/` だけにしてください。`config/` や `data/` などを公開すると、パスワードのハッシュやページの内容が漏れます。
> - 初期設定では、ログインしなくても誰でもページを編集できます。制限する場合は、管理画面の「環境設定」で変更してください。

## 設定

| 設定するもの | 場所 |
| --- | --- |
| ディレクトリ、バックアップの世代数、プロキシなど | `setup.dat` |
| サイト名、編集の権限、テーマ、ユーザ、プラグインなど | ログイン後の管理画面（`config/` に保存されます） |

## ディレクトリ構成

| パス | 内容 |
| --- | --- |
| `wiki.cgi` | 起動用のCGIスクリプト |
| `setup.dat` | 基本設定 |
| `lib/` | Wiki本体 |
| `plugin/` | プラグイン |
| `tmpl/` | HTMLテンプレート |
| `theme/` | テーマ（CSS、画像） |
| `config/` | 管理画面で変更する設定とユーザ情報 |
| `data/` | ページのデータ（`.wiki`） |
| `fswiki/` | 参照用のPerl版FSWiki（サブモジュール。動作には不要） |

Perl版のソースを参照する場合は、`git submodule update --init` で取得します。

## ライセンス

Ruby FreeStyle Wikiは、GNU GPLライセンスのもとで配布、改変が許可されるフリーソフトウェアです。全文は [LICENSE](LICENSE)（GPL v3）を参照してください。

オリジナルのFreeStyle Wiki: Copyright (C) 2002 FreeStyle Wiki Development Team
