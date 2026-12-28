# frozen_string_literal: true

module Plugin
  module Core
    # 文字列を、Wikiの書式を解釈せずにそのまま表示するインラインプラグイン
    #
    #   {{raw '''文字列'''}}
    class Raw
      def inline(_wiki, text = nil)
        Util.escape_html(text)
      end
    end
  end
end
