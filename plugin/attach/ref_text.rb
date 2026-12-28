# frozen_string_literal: true

require_relative 'storage'

module Plugin
  module Attach
    # 添付したテキストファイルを表示します。
    #
    #   {{ref_text ファイル名}}
    #
    # 別のページに添付されたファイルを参照することもできます。
    #
    #   {{ref_text ファイル名,ページ名}}
    class RefText
      def paragraph(wiki, file = nil, page = nil)
        return failure('ファイルが指定されていません。') if file.to_s.empty?

        page = wiki.get_cgi.param('page') if page.to_s.empty?
        return failure('ページの参照権限がありません。') unless wiki.can_show(page)
        return failure('ファイルが存在しません。') unless Storage.exist?(wiki, page, file)

        # 行頭に空白を付けて、整形済みテキストとして表示する
        text = Util.guess_utf8(File.binread(Storage.path(wiki, page, file)))
        text.gsub(/\r\n?/, "\n").split("\n").map { |line| " #{line}\n" }.join
      end

      private

      def failure(message)
        Util.paragraph_error(message, 'WIKI')
      end
    end
  end
end
