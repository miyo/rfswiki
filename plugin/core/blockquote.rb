# frozen_string_literal: true

module Plugin
  module Core
    # 引用文を出力するブロックプラグイン
    #
    #   {{bq
    #   内容
    #   }}
    class Blockquote
      def block(_wiki, text)
        "<blockquote>#{text.split("\n").map { |line| "<p>#{Util.escape_html(line)}</p>" }.join}</blockquote>"
      end
    end
  end
end
