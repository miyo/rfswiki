# frozen_string_literal: true

module Plugin
  module Bugtrack
    # BugTrackの状態変更用プラグインです。
    #
    # 状態を変更する為のフォームを表示します。
    #
    #   {{bugstate 対象のページ(省略時は表示しているページ)}}
    #
    # フォームから状態を変更すると対象のページの以下の部分を
    # 書き変えてもともと表示していたページを表示します。
    #
    #   *状態： ...
    class BugState
      STATES = %w[提案 着手 完了 リリース済 保留 却下].freeze

      # 状態を変更するフォーム。1つの画面に複数表示する場合は、idが重ならないよう
      # prefixを指定する。
      def self.form(wiki, source, prefix = 'state')
        current = wiki.get_page(source)[/^\*状態：[ \t]*(.*)$/, 1].to_s.strip
        buttons = STATES.each.with_index(1).map do |state, number|
          id = "#{prefix}_#{number}"
          "  <input id=\"#{id}\" name=\"state\" type=\"radio\" value=\"#{state}\"" \
            "#{' checked="checked"' if state == current}><label for=\"#{id}\">#{state}</label>\n"
        end
        "<form action=\"#{wiki.create_url}\" method=\"post\">\n#{buttons.join}" \
          "  <input name=\"page\" type=\"hidden\" value=\"#{Util.escape_html(wiki.get_cgi.param('page'))}\">\n" \
          "  <input name=\"source\" type=\"hidden\" value=\"#{Util.escape_html(source)}\">\n" \
          "  <input name=\"action\" type=\"hidden\" value=\"BUG_STATE\">\n" \
          "  <input type=\"submit\" value=\"変更\">\n</form>"
      end

      def paragraph(wiki, source = nil)
        source = wiki.get_cgi.param('page') if source.to_s.empty?
        return Util.paragraph_error('ページの参照権限がありません。') unless wiki.can_show(source)

        self.class.form(wiki, source)
      end
    end
  end
end
