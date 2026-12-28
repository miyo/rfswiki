# frozen_string_literal: true

module Plugin
  module Admin
    # ログイン、ログアウトと、管理画面のメニューの表示を行うアクションハンドラ
    class Login
      def do_action(wiki)
        wiki.set_title('管理')
        cgi = wiki.get_cgi
        return logout(wiki) if cgi.submitted?('logout')

        login = wiki.get_login_info
        return menu(wiki, login) if login
        return login(wiki) if cgi.submitted?('id') && cgi.submitted?('pass')

        login_form(wiki)
      end

      private

      def login(wiki)
        cgi  = wiki.get_cgi
        id   = cgi.param('id')
        user = wiki.login_check(id, Util.md5(cgi.param('pass'), id))
        return wiki.error(401, 'IDもしくはパスワードが違います。') if user.nil?

        session = cgi.get_session(wiki, true)
        %w[id type path].each { |name| session.set_param("wiki_#{name}", user[name]) }
        session.flush

        page = cgi.param('page').to_s
        wiki.redirect_url(page.empty? ? wiki.create_url('action' => 'LOGIN') : wiki.create_page_url(page))
      end

      def logout(wiki)
        wiki.get_cgi.delete_session(wiki)
        wiki.redirect_url(wiki.create_url('action' => 'LOGIN'))
      end

      # 管理画面のメニュー（一般ユーザの場合はログインユーザ用の項目だけ）
      def menu(wiki, login)
        items = wiki.get_admin_menu
        items = items.select { |item| item['type'] == 1 } unless login['type'].to_i.zero?
        list  = items.map do |item|
          "<li><a href=\"#{item['url']}\">#{item['label']}</a> - #{Util.escape_html(item['desc'])}</li>\n"
        end
        <<~HTML
          <h2>ログイン中</h2>
          <ul>
          #{list.join}</ul>
          <form action="#{wiki.create_url}" method="POST">
            <input type="submit" name="logout" value="ログアウト">
            <input type="hidden" name="action" value="LOGIN">
          </form>
        HTML
      end

      def login_form(wiki)
        template = HTMLTemplate.new("#{wiki.config('tmpl_dir')}/login.tmpl")
        template.param('ACCEPT_USER_REGISTER' => wiki.config('accept_user_register'),
                       'URL'                  => wiki.create_url,
                       'PAGE'                 => wiki.get_cgi.param('page').to_s)
        template.output
      end
    end
  end
end
