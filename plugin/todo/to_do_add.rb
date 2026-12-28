# frozen_string_literal: true

module Plugin
  module Todo
    # ToDoリストに項目を追加するためのフォームを出力します。
    #
    #   {{todoadd ToDo(ToDoを記述したページ、省略可)}}
    #
    # フォームに記入して追加を押すと、ToDoリスト用の項目が追加されます。
    # ページ名を省略した場合は、この行の前に追加します。
    # ページ名を指定した場合は、指定したページの最後に追加します。
    # 追加できるのは、そのページを編集できるユーザだけです。
    class ToDoAdd
      def paragraph(wiki, target = nil)
        page = wiki.get_cgi.param('page').to_s
        return '' if page.empty?

        target = page if target.to_s.empty?
        return Util.paragraph_error("#{target}が存在しません。") unless wiki.page_exists(target)

        "<form method=\"post\" action=\"#{wiki.create_url}\">\n" \
          '優先度：<input type="text" name="priority" size="3"> ' \
          '行動：<input type="text" name="dothing" size="40"> ' \
          "<input type=\"submit\" value=\"追加\">\n" \
          "<input type=\"hidden\" name=\"action\" value=\"ADD_TODO\">\n" \
          "<input type=\"hidden\" name=\"page\" value=\"#{Util.escape_html(page)}\">\n" \
          "<input type=\"hidden\" name=\"dist\" value=\"#{Util.escape_html(target)}\">\n" \
          '</form>'
      end
    end
  end
end
