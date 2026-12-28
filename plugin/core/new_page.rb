# frozen_string_literal: true

module Plugin
  module Core
    # ページの作成用フォームを表示するアクションハンドラ
    class NewPage
      def do_action(wiki)
        if wiki.config('accept_edit').to_i.zero? && wiki.get_login_info.nil?
          return wiki.error(403, 'ページの作成は許可されていません。')
        end

        wiki.set_title('新規作成', true)
        <<~HTML
          <form method="post" action="#{wiki.create_url}">
            <input type="text" name="page" size="40">
            <input type="submit" value=" 作成 ">
            <input type="hidden" name="action" value="EDIT">
          </form>
        HTML
      end
    end
  end
end
