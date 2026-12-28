# frozen_string_literal: true

require_relative 'util'

################################################################################
#
# コメントや掲示板など、ページへの投稿を受け付けるプラグインの共通処理
#
################################################################################
module Posting
  NAME_COOKIE  = 'fswiki_post_name'
  COOKIE_LIMIT = 30 * 24 * 60 * 60

  module_function

  # 投稿フォームに最初から入力しておく名前（前回の投稿者名、またはログインID）
  def default_name(wiki)
    name = Util.url_decode(wiki.get_cgi.cookie(NAME_COOKIE).to_s)
    name.empty? ? wiki.get_login_info&.fetch('id').to_s : name
  end

  # 投稿者名をCookieに保存する
  def remember_name(wiki, name)
    wiki.get_cgi.print_cookie(wiki, NAME_COOKIE, Util.url_encode(name), COOKIE_LIMIT)
  end

  # 1行だけの入力欄の値。改行を使ってほかの書式を書き込まれないようにする。
  def line_param(wiki, name)
    Util.trim(wiki.get_cgi.param(name).to_s.gsub(/[\r\n]+/, ' '))
  end

  # ユーザが使用している文法からFSWikiの文法に変換する
  def to_fswiki(wiki, text, inline: true)
    wiki.convert_to_fswiki(text, wiki.get_edit_format, inline)
  end

  # ページの内容をブロックの戻り値に書き換える（nilを返した場合は保存しない）。
  # 同時に投稿されても内容が失われないよう、読み込みから保存までをロックする。
  def update_page(wiki, page)
    lock(wiki) do
      content = yield(wiki.get_page(page))
      wiki.save_page(page, content) if content
    end
  end

  # 「prefix番号」という名前のページを、最後の番号の次の番号で作成し、ページ名を返す
  def create_numbered_page(wiki, prefix)
    lock(wiki) do
      page = "#{prefix}#{numbered_pages(wiki, prefix).map(&:last).max.to_i + 1}"
      wiki.save_page(page, yield(page))
      page
    end
  end

  # 「prefix番号」という名前のページの一覧（[ページ名, 番号]の配列）
  def numbered_pages(wiki, prefix, permit: 'all')
    wiki.get_page_list(permit: permit).filter_map do |page|
      number = page.start_with?(prefix) && page.delete_prefix(prefix)
      [page, number.to_i] if number && Util.check_numeric(number)
    end
  end

  # sourceの中で、パラグラフプラグインnameが書かれているcount番目（1～）の行を
  # ブロックの戻り値で置き換える。該当する行がなければnilを返す。
  # argumentsにfalseを指定すると、引数のないものだけを数える。
  def replace_plugin_line(source, name, count, arguments: true)
    pattern = /\A\{\{#{Regexp.escape(name)}#{'(?:\s.*)?' if arguments}\}\}\z/
    found   = 0
    done    = false
    lines = source.split("\n").map do |line|
      next "#{line}\n" if done || !line.match?(pattern) || (found += 1) != count

      done = true
      yield line
    end
    lines.join if done
  end

  def lock(wiki, &block)
    Util.with_lock("#{wiki.config('log_dir')}/posting", &block)
  end
  private_class_method :lock
end
