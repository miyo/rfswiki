# frozen_string_literal: true

module Plugin
  module Core
    # 整形済みテキストを出力するブロックプラグイン。numを付けると行番号を表示する
    #
    #   {{pre num
    #   内容
    #   }}
    class Pre
      def block(_wiki, text, option = nil)
        lines = text.split("\n")
        width = lines.size.to_s.length
        body  = lines.each.with_index(1).map do |line, number|
          number_label = "#{number.to_s.rjust(width, '0')}|" if option == 'num'
          "#{number_label}#{Util.escape_html(line)}\n"
        end
        "<pre>#{body.join}</pre>"
      end
    end
  end
end
