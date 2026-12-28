# frozen_string_literal: true

require_relative 'article'

module Plugin
  module Bbs
    # bbsプラグインの記事をページに書き込むアクションハンドラ
    class BBSHandler
      def do_action(wiki)
        page  = wiki.get_cgi.param('page').to_s
        count = wiki.get_cgi.param('count').to_i
        return wiki.error(400, 'パラメータが不正です') if page.empty? || count < 1
        return wiki.error(403, 'ページの参照権限がありません。') unless wiki.can_show(page)
        return wiki.error(404, 'ページが存在しません。') unless wiki.page_exists(page)

        article = Article.read(wiki)
        return wiki.error(400, '本文を入力してください。') if article.nil?

        Posting.update_page(wiki, page) do |source|
          Posting.replace_plugin_line(source, 'bbs', count) { |line| "#{line}\n#{Article.source(article)}" }
        end
        wiki.redirect(page)
      end
    end
  end
end
