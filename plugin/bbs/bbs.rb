# frozen_string_literal: true

require_relative 'article'

module Plugin
  module Bbs
    # 掲示板風の投稿フォームを出力します。
    #
    #   {{bbs}}
    #
    # プラグインを記述した場所に掲示板風の投稿フォームを表示します。
    # フォームからの投稿内容はそのページに追加されます。
    #
    # デフォルトでは各投稿記事に返信用のコメントフォームが出力されますが、
    # no_commentオプションをつけるとOFFにすることができます。
    #
    #   {{bbs no_comment}}
    #
    # reverse_commentオプションをつけると各記事につくcommentプラグインに
    # reverseオプションをつけることができ、コメントが新着順表示されるようになります。
    #
    #   {{bbs reverse_comment}}
    class BBS
      def initialize
        @counts = Hash.new(0) # ページごとの、これまでに表示したフォームの数
      end

      def paragraph(wiki, option = nil)
        page = wiki.get_cgi.param('page').to_s
        return '' if page.empty?

        @counts[page] += 1
        Article.form(wiki, option, 'action' => 'BBS', 'page' => page, 'count' => @counts[page])
      end
    end
  end
end
