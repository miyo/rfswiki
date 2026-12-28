# frozen_string_literal: true

require_relative 'storage'
require_relative 'attach_handler'

module Plugin
  module Attach
    # 添付ファイルへのアンカを表示します。
    #
    #   {{ref ファイル名}}
    #
    # 別のページに添付されたファイルを参照することもできます。
    #
    #   {{ref ファイル名,ページ名}}
    #
    # 通常はアンカとしてファイル名が表示されますが、
    # 別名として任意の文字列を表示することもできます。
    #
    #   {{ref ファイル名,ページ名,別名}}
    class Ref
      def inline(wiki, file = nil, page = nil, label = nil)
        return Util.inline_error('ファイルが指定されていません。') if file.to_s.empty?

        page  = wiki.get_cgi.param('page') if page.to_s.empty?
        label = file if label.to_s.empty?
        return Util.inline_error('ページの参照権限がありません。') unless wiki.can_show(page)
        return Util.inline_error('ファイルが存在しません。') unless Storage.exist?(wiki, page, file)

        @counts ||= AttachHandler.download_counts(wiki)
        url = wiki.create_url('action' => 'ATTACH', 'page' => page, 'file' => file)
        "<a href=\"#{url}\">#{Util.escape_html(label)}</a>(#{@counts["#{page}::#{file}"].to_i})"
      end
    end
  end
end
