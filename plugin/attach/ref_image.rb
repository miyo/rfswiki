# frozen_string_literal: true

require_relative 'storage'

module Plugin
  module Attach
    # 添付した画像ファイルを表示します。
    #
    #   {{ref_image ファイル名}}
    #
    # オプションで画像のサイズを指定することができます。
    # 以下の例では幅650ピクセル、高さ400ピクセルで画像を表示します。
    #
    #   {{ref_image ファイル名,w650,h400}}
    #
    # 別のページに添付されたファイルを参照することもできます。
    #
    #   {{ref_image ファイル名,ページ名}}
    class RefImage
      def paragraph(wiki, file = nil, *options)
        return failure('ファイルが指定されていません。') if file.to_s.empty?

        page = width = height = nil
        options.each do |option|
          case option
          when /\Aw([0-9]+)\z/ then width  = $1
          when /\Ah([0-9]+)\z/ then height = $1
          else page = option
          end
        end
        page = wiki.get_cgi.param('page') if page.to_s.empty?
        return failure('ページの参照権限がありません。') unless wiki.can_show(page)
        return failure('ファイルが存在しません。') unless Storage.exist?(wiki, page, file)

        wiki.get_current_parser.l_image(page, file, width, height)
        nil
      end

      private

      def failure(message)
        Util.paragraph_error(message, 'WIKI')
      end
    end
  end
end
