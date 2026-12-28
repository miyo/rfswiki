# frozen_string_literal: true

require_relative 'user_file'

module Plugin
  module Admin
    # ログイン中のユーザが、自分のパスワードを変更するアクションハンドラ
    class AccountHandler
      MIN_LENGTH = 2

      def do_action(wiki)
        wiki.set_title('アカウント情報')
        id = wiki.get_login_info['id']
        wiki.get_cgi.submitted?('changepass') ? change_password(wiki, id) : form(wiki, id)
      end

      private

      def change_password(wiki, id)
        old, new, confirm = %w[pass_old pass1 pass2].map { |name| wiki.get_cgi.param(name).to_s }
        if wiki.login_check(id, Util.md5(old, id)).nil?
          return wiki.error(401, '現在のパスワードが違います。')
        elsif new.length < MIN_LENGTH
          return wiki.error(400, '新しいパスワードが入力されていません。' \
                                 "少なくとも #{MIN_LENGTH} 文字以上入力してください。")
        elsif new != confirm
          return wiki.error(400, '入力された二つのパスワードが合致しません。')
        elsif !UserFile.valid_password?(new)
          return wiki.error(400, 'パスワードには半角の英数字と記号しか使用できません。')
        end

        UserFile.update(wiki) { |users| users[id][0] = Util.md5(new, id) if users.key?(id) }
        wiki.redirect_url(wiki.create_url('action' => 'LOGIN'))
      end

      def form(wiki, id)
        <<~HTML
          <h2>アカウント情報</h2>
          <form action="#{wiki.create_url}" method="POST">
            <table>
            <tr><th>ID</th><td><b>#{Util.escape_html(id)}</b>（変更はできません）</td></tr>
            <tr><th>現在のパスワード</th><td><input type="password" name="pass_old" size="30"></td></tr>
            <tr><th>新しいパスワード</th><td><input type="password" name="pass1" size="30"></td></tr>
            <tr><th>新しいパスワード（確認）</th><td><input type="password" name="pass2" size="30"></td></tr>
            </table>
            <input type="submit" name="changepass" value="変更">
            <input type="hidden" name="action" value="ACCOUNT">
          </form>
        HTML
      end
    end
  end
end
