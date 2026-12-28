# frozen_string_literal: true

module Plugin
  module Footnote
    # 脚注プラグインです。
    #
    # 使い方は以下のように脚注の文章を書きます。
    #
    #   {{fn この文章がfootnote_listで表示されます}}
    #
    # このプラグインの表示自体は[1]とかになります。
    class Footnote
      def initialize
        @count = 0
      end

      def inline(wiki, text = nil)
        @count += 1
        wiki.do_hook('footnote', { 'id' => @count, 'text' => text.to_s })
        "<sup class=\"fn\">[<a id=\"FNR_#{@count}\" name=\"FNR_#{@count}\" href=\"#FN_#{@count}\" " \
          "title=\"#{Util.escape_html(text)}\">#{@count}</a>]</sup>"
      end
    end
  end
end
