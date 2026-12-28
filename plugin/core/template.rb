# frozen_string_literal: true

module Plugin
  module Core
    # 編集画面で、ページのテンプレートを選択するフォームを表示するプラグイン
    #
    # 名前が「Template/」で始まるページをテンプレートとして使用できる。
    class Template
      def editform(wiki)
        cgi  = wiki.get_cgi
        page = cgi.param('page')
        return '' if wiki.page_exists(page) # 新規作成時のみ

        templates = wiki.get_page_list(permit: 'show').select { |name| name.start_with?('Template/') }
        return '' if templates.empty?

        options = templates.map do |name|
          selected = ' selected' if name == cgi.param('template')
          "    <option value=\"#{Util.escape_html(name)}\"#{selected}>#{Util.escape_html(name)}</option>\n"
        end
        <<~HTML
          <form action="#{wiki.create_url}" method="POST">
            テンプレート
            <select name="template">
          #{options.join}  </select>
            <input type="submit" value="読込み">
            <input type="hidden" name="action" value="EDIT">
            <input type="hidden" name="page" value="#{Util.escape_html(page)}">
          </form>
        HTML
      end
    end
  end
end
