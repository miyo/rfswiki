# frozen_string_literal: true

module Plugin
  module Core
    # ページのソースを表示するアクションハンドラ
    class Source
      def do_action(wiki)
        cgi  = wiki.get_cgi
        page = cgi.param('page').to_s
        page = wiki.config('frontpage') if page.empty?
        return wiki.error(403, '参照権限がありません。') unless wiki.can_show(page)

        generation = cgi.param('generation').to_s
        source = generation.empty? ? wiki.get_page(page) : wiki.get_backup(page, generation)
        print_source(wiki.convert_from_fswiki(source, wiki.get_edit_format))
        exit
      end

      # ページの表示時に「ソース」メニューを有効にするフック
      def hook(wiki, _name)
        wiki.add_menu('ソース', wiki.create_url('action' => 'SOURCE', 'page' => wiki.get_cgi.param('page')))
      end

      private

      def print_source(source)
        # HTMLと解釈されないようにする
        $stdout.print "X-Content-Type-Options: nosniff\n"
        if Util.handyphone?
          $stdout.print "Content-Type: text/plain;charset=Shift_JIS\n\n"
          $stdout.print source.encode(Encoding::Windows_31J, undef: :replace, replace: '?')
        else
          $stdout.print "Content-Type: text/plain;charset=EUC-JP\n\n"
          $stdout.print Util.to_euc(source)
        end
      end
    end
  end
end
