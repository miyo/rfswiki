# frozen_string_literal: true

require_relative 'pdf_parser'

module Plugin
  module Pdf
    # ページをPDFに変換して出力するアクションハンドラ
    #
    # プラグインの出力はユーザの権限によって変わるので、作成したPDFは保存しない。
    class PDFMaker
      def do_action(wiki)
        page = wiki.get_cgi.param('page').to_s
        page = wiki.config('frontpage') if page.empty?
        return wiki.error(404, 'ページがありません。') unless wiki.page_exists(page)
        return wiki.error(403, 'ページの参照権限がありません。') unless wiki.can_show(page)

        wiki.get_cgi.set_param('page', page) # pagenameプラグインなどが使用する
        parser = PDFParser.new(wiki)
        parser.parse(wiki.get_page(page))
        pdf = parser.output

        $stdout.print "Pragma: no-cache\nCache-Control: no-cache\nContent-Type: application/pdf\n"
        $stdout.print Util.make_content_disposition("#{page.tr('/";', "-':")}.pdf", 'inline')
        $stdout.print pdf
        exit
      end

      # ページの表示時に「PDF」メニューを有効にするフック
      def hook(wiki, _name)
        page = wiki.get_cgi.param('page')
        wiki.add_menu('PDF', wiki.create_url('action' => 'PDF', 'page' => page))
      end
    end
  end
end
