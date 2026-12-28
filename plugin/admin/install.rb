# frozen_string_literal: true

module Plugin
  module Admin
    # ログイン機能、管理画面を提供します。
    class Install
      # [アクション, クラス, メニューの名前, 優先度, 説明]
      ADMIN_PAGES = [
        ['ADMINCONFIG',  'AdminConfigHandler',      '環境設定',         999, 'FSWiki全体の動作に関する設定を行います。'],
        ['ADMINSTYLE',   'AdminStyleHandler',       'スタイル設定',     998, '見栄えに関する設定を行います。'],
        ['ADMINUSER',    'AdminUserHandler',        'ユーザ管理',       997, 'ユーザの追加、変更、削除を行います。'],
        ['ADMINPAGE',    'AdminPageHandler',        'ページ管理',       996, 'ページの凍結、アクセス権限、一括削除を行います。'],
        ['ADMINDELETED', 'AdminDeletedPageHandler', '削除されたページ', 995, '削除されたページの確認と復元を行います。'],
        ['ADMINPLUGIN',  'AdminPluginHandler',      'プラグイン設定',   994, 'プラグインの有効化、無効化を行います。'],
        ['ADMINLOG',     'AdminLogHandler',         'ログ・キャッシュ', 992, 'ログファイル、キャッシュファイルのダウンロードと削除を行います。'],
        ['ADMINSPAM',    'AdminSpamHandler',        'スパム対策',       991, 'スパム対策用の設定を行います。']
      ].freeze

      def self.install(wiki)
        add_login_menu(wiki)
        wiki.add_handler('LOGIN', 'Plugin::Admin::Login')

        ADMIN_PAGES.each do |action, class_name, label, weight, desc|
          wiki.add_admin_menu(label, wiki.create_url('action' => action), weight, desc)
          wiki.add_admin_handler(action, "Plugin::Admin::#{class_name}")
        end
        wiki.add_user_menu('パスワードの変更', wiki.create_url('action' => 'ACCOUNT'), 500,
                           '自分のパスワードを変更します。')
        wiki.add_user_handler('ACCOUNT', 'Plugin::Admin::AccountHandler')

        wiki.add_editform_plugin('Plugin::Admin::PermissionForm', 101)
        wiki.add_admin_handler('CHANGE_PAGE_PERMISSION', 'Plugin::Admin::PermissionForm')
        if wiki.config('accept_user_register').to_i == 1
          wiki.add_handler('USERREGISTER', 'Plugin::Admin::UserRegisterHandler')
        end
        wiki.add_hook('delete', 'Plugin::Admin::AdminDeletedPageHandler')
      end

      def self.add_login_menu(wiki)
        page = wiki.get_cgi.param('page').to_s
        if wiki.get_login_info
          wiki.add_menu('管理', wiki.create_url('action' => 'LOGIN'), 0)
        else
          # ログイン後に元のページに戻れるようにする
          params = page.empty? ? {} : { 'page' => page }
          wiki.add_menu('ログイン', wiki.create_url({ 'action' => 'LOGIN' }.merge(params)), 0)
        end
      end
      private_class_method :add_login_menu
    end
  end
end
