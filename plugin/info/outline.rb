# frozen_string_literal: true

require_relative 'outline_parser'

module Plugin
  module Info
    # ページのアウトラインを表示します。
    #
    #   {{outline}}
    #
    # デフォルトでは表示中のページのアウトラインを表示しますが、
    # 指定したページのアウトラインを表示する事も出来ます。
    #
    #   {{outline ページ名}}
    class Outline
      def paragraph(wiki, page = nil)
        current = wiki.get_cgi.param('page')
        page    = current if page.to_s.empty?
        return unless wiki.can_show(page)

        # 他のページの場合は、そのページの見出しへのリンクにする
        url = page == current ? '' : wiki.create_page_url(page)
        OutlineParser.new(wiki, url).outline(wiki.get_page(page))
      end
    end
  end
end
