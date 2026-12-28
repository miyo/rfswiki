# frozen_string_literal: true

module Plugin
  module Format
    # 編集フォーマットを選択するためのプラグインです。
    #
    #   {{select_format}}
    class FormatSelector
      COOKIE_LIMIT = 30 * 24 * 60 * 60

      def paragraph(wiki)
        current = wiki.get_edit_format
        options = wiki.get_format_names.map do |name|
          "    <option value=\"#{Util.escape_html(name)}\"#{' selected' if name == current}>" \
            "#{Util.escape_html(name)}</option>\n"
        end
        <<~HTML
          <form action="#{wiki.create_url}" method="POST">
            <input type="hidden" name="action" value="CHANGE_FORMAT">
            <input type="hidden" name="query" value="#{Util.escape_html(ENV['QUERY_STRING'])}">
            <select name="format">
          #{options.join}  </select>
            <input type="submit" value="変更">
          </form>
        HTML
      end

      # 選択された書式をCookieに保存し、元の画面に戻る
      def do_action(wiki)
        cgi    = wiki.get_cgi
        format = cgi.param('format')
        if cgi.submitted?('format')
          return wiki.error(400, '書式の指定が不正です。') unless wiki.get_format_names.include?(format)

          cgi.print_cookie(wiki, 'edit_format', format, COOKIE_LIMIT)
        end

        # リダイレクト先に使うので、URLに使える文字だけの場合に限る
        query = cgi.param('query').to_s[/\A[\w.%~+=&;:\/-]+\z/]
        wiki.redirect_url("#{wiki.create_url}#{"?#{Util.escape_html(query)}" if query}")
      end
    end
  end
end
