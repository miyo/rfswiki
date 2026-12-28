# frozen_string_literal: true

require_relative 'article'

module Plugin
  module Bbs
    # 掲示板風の投稿フォームを出力します。１件の投稿が１ページとなり、ページ処理もサポートします。
    #
    #   {{bbs2 掲示板の名前,表示件数}}
    #
    # bbsプラグインとの違いは１件の投稿が１つのページとして作成され、
    # 一覧表示されることです。一覧は指定件数ずつ表示されるため、
    # 件数が増えた場合に過去ログを手動で編集する必要がありません。
    # 表示件数を省略した場合は10件ずつ表示されます。
    #
    # デフォルトでは各投稿記事に返信用のコメントフォームが出力されますが、
    # no_commentオプションをつけるとOFFにすることができます。
    #
    #   {{bbs2 掲示板の名前,表示件数,no_comment}}
    #
    # reverse_commentオプションをつけると各記事につくcommentプラグインに
    # reverseオプションをつけることができ、コメントが新着順表示されるようになります。
    #
    #   {{bbs2 掲示板の名前,表示件数,reverse_comment}}
    #
    # no_listオプションをつけると記事の一覧は表示せず、投稿フォームだけを表示します。
    # この場合はbbs2listプラグインを使って記事の一覧を表示することができます。
    #
    #   {{bbs2 掲示板の名前,no_list}}
    class BBS2
      def paragraph(wiki, name = nil, limit = nil, option = nil)
        return Util.paragraph_error('掲示板の名前が指定されていません。') if name.to_s.empty?

        limit, option = 10, limit unless Util.check_numeric(limit)
        form = Article.form(wiki, option, 'action' => 'BBS2', 'bbsname' => name)
        return form if option == 'no_list'

        "#{form}#{wiki.process_wiki("{{bbs2list #{name},#{limit}}}")}"
      end
    end
  end
end
