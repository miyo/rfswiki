# frozen_string_literal: true

module Plugin
  module Core
    # ページの一覧を新着順に表示するアクションハンドラ
    class ListPage
      def do_action(wiki)
        wiki.set_title('ページの一覧')
        pages    = wiki.get_page_list(sort: 'last_modified', permit: 'show')
        per_page = wiki.config('pagelist').to_i # 1画面に表示する件数（0なら全件）
        return list(wiki, pages) unless per_page.positive?

        current = [wiki.get_cgi.param('cnt').to_i, 0].max
        list(wiki, pages[current * per_page, per_page] || []) +
          navigation(wiki, (pages.size.to_f / per_page).ceil, current)
      end

      private

      def list(wiki, pages)
        items = pages.map do |page|
          "<li><a href=\"#{wiki.create_page_url(page)}\">#{Util.escape_html(page)}</a>" \
            " - #{Util.format_date(wiki.get_last_modified2(page))}</li>\n"
        end
        "<ul>\n#{items.join}</ul>\n"
      end

      def navigation(wiki, count, current)
        links = (0...count).map do |index|
          next "#{index + 1} " if index == current

          "<a href=\"#{wiki.create_url('action' => 'LIST', 'cnt' => index)}\">#{index + 1}</a> "
        end
        "<p>[ #{links.join}]</p>\n"
      end
    end
  end
end
