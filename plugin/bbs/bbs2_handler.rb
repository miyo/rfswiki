# frozen_string_literal: true

require_relative 'article'

module Plugin
  module Bbs
    # bbs2プラグインの記事を、新しいページとして作成するアクションハンドラ
    class BBS2Handler
      def do_action(wiki)
        name = wiki.get_cgi.param('bbsname').to_s
        return wiki.error(400, 'パラメータが不正です。') if name.empty? || !Util.check_pagename("BBS-#{name}/1")

        article = Article.read(wiki)
        return wiki.error(400, '本文を入力してください。') if article.nil?

        page = Posting.create_numbered_page(wiki, "BBS-#{name}/") do |new_page|
          Article.source(article, "[[#{article[:subject]}|#{new_page}]]")
        end
        wiki.redirect(page)
      end
    end
  end
end
