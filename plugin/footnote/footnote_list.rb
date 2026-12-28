# frozen_string_literal: true

module Plugin
  module Footnote
    # 脚注リストプラグインです。
    #
    #   {{footnote_list}}
    #
    # 脚注プラグインで蓄えられた脚注文書をリスト表示します。
    class FootnoteList
      def initialize
        @notes = []
      end

      def paragraph(_wiki)
        return '' if @notes.empty?

        items = @notes.map do |note|
          id = note['id']
          "<li>[<a id=\"FN_#{id}\" name=\"FN_#{id}\" href=\"#FNR_#{id}\">#{id}</a>]" \
            "#{Util.escape_html(note['text'])}</li>"
        end
        @notes = [] # 次のfootnote_listには、これ以降の脚注だけを表示する
        "<ul class=\"fnlist\">#{items.join}</ul>"
      end

      # 脚注プラグインから呼び出される
      def hook(_wiki, _name, note)
        @notes << note
      end
    end
  end
end
