# frozen_string_literal: true

require_relative 'user_file'

module Plugin
  module Admin
    # 一般ユーザの登録を受け付けるアクションハンドラ（環境設定で許可した場合のみ有効）
    class UserRegisterHandler
      def do_action(wiki)
        wiki.set_title('ユーザ情報の登録')
        wiki.get_cgi.submitted?('saveuser') ? save_user(wiki) : form(wiki)
      end

      private

      def save_user(wiki)
        id, pass = %w[id pass].map { |name| wiki.get_cgi.param(name).to_s }
        return wiki.error(400, 'ID、パスワードを指定してください。') if id.empty? || pass.empty?
        unless UserFile.valid_id?(id) && UserFile.valid_password?(pass)
          return wiki.error(400, 'IDには半角英数字と-_、パスワードには半角の英数字と記号しか使用できません。')
        end

        added = false
        UserFile.update(wiki) do |users|
          unless users.key?(id)
            users[id] = [Util.md5(pass, id), '1']
            added = true
          end
        end
        return wiki.error(400, '入力されたIDはすでに使用されています。') unless added

        '<p>ユーザ情報を登録しました。引き続き' \
          "<a href=\"#{wiki.create_url('action' => 'LOGIN')}\">ログイン</a>してください。</p>"
      end

      def form(wiki)
        <<~HTML
          <h2>ユーザ情報の登録</h2>
          <form action="#{wiki.create_url}" method="POST">
            <h3>ID</h3>
            <p><input type="text" name="id" size="20"></p>
            <h3>パスワード</h3>
            <p><input type="password" name="pass" size="20"></p>
            <input type="submit" name="saveuser" value="登録">
            <input type="hidden" name="action" value="USERREGISTER">
          </form>
        HTML
      end
    end
  end
end
