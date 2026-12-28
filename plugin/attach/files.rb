# frozen_string_literal: true

require_relative 'storage'

module Plugin
  module Attach
    # そのページに添付されているファイルを一覧表示します。
    #
    # FooterやMenuに記述しておくと便利です。
    #
    #   {{files}}
    #
    # Menuに記述する場合など、vオプションをつけると縦に表示することができます。
    #
    #   {{files v}}
    class Files
      def paragraph(wiki, way = nil)
        page = wiki.get_cgi.param('page')
        return unless wiki.can_show(page)

        deletable = Storage.can_delete?(wiki, page)
        links     = Storage.list(wiki, page).map { |file| link(wiki, page, file, deletable) }
        return links.map { |html| "#{html}\n" }.join unless way.to_s.casecmp?('v')

        "<ul>\n#{links.map { |html| "<li>#{html}</li>\n" }.join}</ul>\n"
      end

      private

      def link(wiki, page, file, deletable)
        params = { 'action' => 'ATTACH', 'page' => page, 'file' => file }
        html   = "<a href=\"#{wiki.create_url(params)}\">#{Util.escape_html(file)}</a>"
        return html unless deletable

        "#{html}[<a href=\"#{wiki.create_url(params.merge('CONFIRM' => 'yes'))}\">削除</a>]"
      end
    end
  end
end
