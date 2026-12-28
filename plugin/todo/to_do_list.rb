# frozen_string_literal: true

module Plugin
  module Todo
    # ToDoリストを表示します。
    #
    # まず適当なページにToDoを記述します。ToDoの記述は以下のような感じです。
    #
    #   * 22(優先度) トイレットペーパーを買う(行動)
    #
    # 優先度と行動の間は空白を一つ以上空けてください。
    # プラグインの使い方は以下のようになります。
    #
    #   {{todolist ToDo(ToDoを記述したページ),5(表示する件数、省略可)}}
    #
    # 優先度の高い順に上から表示されます。
    # alwaysオプションをつけるとチェックボックスと完了ボタンが表示され、
    # ToDoが完了したらチェックボックスにチェックを入れて「完了」を押すと
    # ToDoを記述したページでは
    #
    #   * 済 22 トイレットペーパーを買う
    #
    # のように変更されtodolistから外されます。
    # なお、alwaysオプションをつけていない場合でも、
    # ログインすれば同様のフォームが表示されます。
    # どちらの場合も、ToDoを記述したページを編集できるユーザに限ります。
    class ToDoList
      def paragraph(wiki, source = nil, count = nil, option = nil)
        return Util.paragraph_error('ページを指定してください。') if source.to_s.empty?
        return Util.paragraph_error("#{source}が存在しません。") unless wiki.page_exists(source)
        return Util.paragraph_error('ページの参照権がありません。') unless wiki.can_show(source)

        always = [count, option].include?('always')
        form   = (always || wiki.get_login_info) && wiki.can_modify_page(source)
        items  = todos(wiki, source)
        items  = items.first(count.to_i) if count.to_i.positive?
        list   = items.each_with_index.map { |todo, index| item(wiki, todo, index, form) }
        html   = "<ol>\n#{list.join}</ol>"
        form ? wrap_form(wiki, source, html) : html
      end

      private

      # [優先度, 行動] を優先度の高い順に並べたもの
      def todos(wiki, source)
        wiki.get_page(source).split("\n").filter_map { |line| line.match(/\A\*\s*(\d+)\s+(.*)/)&.captures }
            .each_with_index.sort_by { |(priority, _), index| [-priority.to_i, index] }.map(&:first)
      end

      def item(wiki, (priority, action), index, form)
        html = wiki.process_wiki(action).gsub(%r{</?p>}, '')
        if form
          html = "<label><input name=\"todo.#{index}\" type=\"checkbox\" " \
                 "value=\"#{Util.escape_html(action)}\">#{html}</label>"
        end
        "<li value=\"#{priority}\">#{html}</li>\n"
      end

      def wrap_form(wiki, source, html)
        page = wiki.get_cgi.param('page')
        "<div class=\"todo\"><form action=\"#{wiki.create_url}\" method=\"POST\">\n" \
          "<input type=\"hidden\" name=\"source\" value=\"#{Util.escape_html(source)}\">\n" \
          "<input type=\"hidden\" name=\"page\" value=\"#{Util.escape_html(page)}\">\n" \
          "<input type=\"hidden\" name=\"action\" value=\"FINISH_TODO\">" \
          "#{html}<input type=\"submit\" name=\"FINISH\" value=\"完了\"></form></div>"
      end
    end
  end
end
