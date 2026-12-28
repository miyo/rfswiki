# frozen_string_literal: true

module Plugin
  module Admin
    # 編集画面に、参照権限と凍結を変更するフォームを表示するプラグイン（管理者のみ）
    class PermissionForm
      LEVELS = { '0' => '全員に公開', '1' => 'ユーザのみ', '2' => '管理者のみ' }.freeze

      def editform(wiki)
        page  = wiki.get_cgi.param('page')
        login = wiki.get_login_info
        return '' unless login && login['type'].to_i.zero? && wiki.page_exists(page)

        current = wiki.get_page_level(page).to_s
        levels  = LEVELS.map do |level, label|
          id = "show_level_#{level}"
          "<input type=\"radio\" id=\"#{id}\" name=\"show_level\" value=\"#{level}\"" \
            "#{' checked' if level == current}><label for=\"#{id}\">#{label}</label>"
        end
        name, label = wiki.is_freeze(page) ? %w[unfreeze 凍結を解除] : %w[freeze ページを凍結]
        <<~HTML
          <h2>ページの参照・更新権限</h2>
          <form action="#{wiki.create_url}" method="POST">
          #{levels.join("\n")}
          <input type="submit" name="change_show_level" value="参照権限を変更">
          <input type="submit" name="#{name}" value="#{label}">
          <input type="hidden" name="page" value="#{Util.escape_html(page)}">
          <input type="hidden" name="action" value="CHANGE_PAGE_PERMISSION">
          </form>
        HTML
      end

      def do_action(wiki)
        cgi  = wiki.get_cgi
        page = cgi.param('page')
        return wiki.error(404, 'ページが存在しません。') unless wiki.page_exists(page)

        if cgi.submitted?('change_show_level')
          level = cgi.param('show_level')
          return wiki.error(400, 'パラメータが不正です。') unless LEVELS.key?(level)

          wiki.set_page_level(page, level)
        elsif cgi.submitted?('unfreeze')
          wiki.un_freeze_page(page)
        elsif cgi.submitted?('freeze')
          wiki.freeze_page(page)
        end
        wiki.redirect(page)
      end
    end
  end
end
