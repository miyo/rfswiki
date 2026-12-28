# frozen_string_literal: true

require_relative 'user_file'

module Plugin
  module Admin
    # ユーザの追加、変更、削除を行うアクションハンドラ
    class AdminUserHandler
      TYPES = { '0' => '管理者', '1' => '一般' }.freeze

      def do_action(wiki)
        wiki.set_title('ユーザ管理')
        cgi = wiki.get_cgi
        if    cgi.submitted?('delete')         then delete_user(wiki, cgi.param('delete'))
        elsif cgi.submitted?('saveuser')       then save_user(wiki)
        elsif cgi.submitted?('changepass')     then change_password(wiki)
        elsif !cgi.param('regist').to_s.empty? then add_form(wiki)
        elsif !cgi.param('update').to_s.empty? then update_form(wiki, cgi.param('update'))
        else  user_list(wiki)
        end
      end

      private

      def reload(wiki)
        wiki.redirect_url(wiki.create_url('action' => 'ADMINUSER'))
      end

      #=====================================================================
      # 保存
      #=====================================================================

      # ユーザの追加、または種別の変更
      def save_user(wiki)
        id, pass, type = %w[id pass type].map { |name| wiki.get_cgi.param(name).to_s }
        users = UserFile.load(wiki)
        unless TYPES.key?(type) && !id.empty? && (users.key?(id) || !pass.empty?)
          return wiki.error(400, 'ID、パスワード、ユーザ種別を指定してください。')
        end
        return wiki.error(400, last_admin_message) if type != '0' && !UserFile.other_admin?(users, id)

        if users.key?(id)
          UserFile.update(wiki) { |hash| hash[id][1] = type if hash.key?(id) }
        elsif UserFile.valid_id?(id) && UserFile.valid_password?(pass)
          UserFile.update(wiki) { |hash| hash[id] ||= [Util.md5(pass, id), type] }
        else
          return wiki.error(400, 'IDには半角英数字と-_、パスワードには半角の英数字と記号しか使用できません。')
        end
        reload(wiki)
      end

      def change_password(wiki)
        id, pass = %w[id pass].map { |name| wiki.get_cgi.param(name).to_s }
        return wiki.error(404, 'ユーザが存在しません。') unless UserFile.load(wiki).key?(id)
        unless UserFile.valid_password?(pass)
          return wiki.error(400, 'パスワードを半角の英数字と記号で指定してください。')
        end

        UserFile.update(wiki) { |users| users[id][0] = Util.md5(pass, id) if users.key?(id) }
        reload(wiki)
      end

      def delete_user(wiki, id)
        return wiki.error(400, last_admin_message) unless UserFile.other_admin?(UserFile.load(wiki), id)

        UserFile.update(wiki) { |users| users.delete(id) }
        reload(wiki)
      end

      # 誰も管理画面を使えなくなることを防ぐ
      def last_admin_message
        '管理者が1人もいなくなるため、変更できません。'
      end

      #=====================================================================
      # 画面
      #=====================================================================

      def user_list(wiki)
        rows = UserFile.load(wiki).sort.map do |id, (_pass, type)|
          name = Util.escape_html(id)
          <<~HTML
            <tr>
              <td>#{name}</td>
              <td>#{type.to_i.zero? ? '管理者' : '一般'}</td>
              <td><a href="#{wiki.create_url('action' => 'ADMINUSER', 'update' => id)}">変更</a></td>
              <td><button type="submit" name="delete" value="#{name}" onclick="return confirm('削除してよろしいですか？')">削除</button></td>
            </tr>
          HTML
        end
        <<~HTML
          <h2>ユーザ一覧</h2>
          <form action="#{wiki.create_url}" method="POST">
          <table>
          <tr><th>ID</th><th>種別</th><th colspan="2">操作</th></tr>
          #{rows.join}</table>
          <input type="hidden" name="action" value="ADMINUSER">
          </form>
          <form action="#{wiki.create_url}" method="GET">
            <input type="submit" name="regist" value="ユーザの追加">
            <input type="hidden" name="action" value="ADMINUSER">
          </form>
        HTML
      end

      def add_form(wiki)
        <<~HTML
          <h2>ユーザの追加</h2>
          <form action="#{wiki.create_url}" method="POST">
            <h3>ID</h3>
            <p><input type="text" name="id" size="20"></p>
            <h3>パスワード</h3>
            <p><input type="password" name="pass" size="20"></p>
            <h3>種別</h3>
            <p>#{type_buttons('0')}</p>
            <input type="submit" name="saveuser" value="追加">
            <input type="hidden" name="action" value="ADMINUSER">
          </form>
          #{back_link(wiki)}
        HTML
      end

      def update_form(wiki, id)
        _pass, type = UserFile.load(wiki)[id]
        return wiki.error(404, 'ユーザが存在しません。') if type.nil?

        name   = Util.escape_html(id)
        hidden = "<input type=\"hidden\" name=\"action\" value=\"ADMINUSER\">" \
                 "<input type=\"hidden\" name=\"id\" value=\"#{name}\">"
        <<~HTML
          <h2>ユーザの変更</h2>
          <form action="#{wiki.create_url}" method="POST">
            <h3>ID</h3>
            <p><b>#{name}</b>（変更はできません）</p>
            <h3>種別</h3>
            <p>#{type_buttons(type.to_i.to_s)}</p>
            <input type="submit" name="saveuser" value="変更">
            #{hidden}
          </form>
          <h2>パスワードの変更</h2>
          <form action="#{wiki.create_url}" method="POST">
            <h3>新しいパスワード</h3>
            <p><input type="password" name="pass" size="30"></p>
            <input type="submit" name="changepass" value="変更">
            #{hidden}
          </form>
          #{back_link(wiki)}
        HTML
      end

      def type_buttons(current)
        TYPES.map do |type, label|
          "<input type=\"radio\" name=\"type\" value=\"#{type}\" id=\"type_#{type}\"" \
            "#{' checked' if type == current}><label for=\"type_#{type}\">#{label}</label>"
        end.join("\n")
      end

      def back_link(wiki)
        "[<a href=\"#{wiki.create_url('action' => 'ADMINUSER')}\">戻る</a>]"
      end
    end
  end
end
