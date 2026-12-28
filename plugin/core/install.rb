# frozen_string_literal: true

module Plugin
  module Core
    # FreeStyleWikiの基本的な機能を提供するプラグイン
    class Install
      def self.install(wiki)
        all_backups = wiki.storage.backup_type == 'all'

        # URLが空の項目は、ページの表示時にフックでURLが設定された場合だけ表示される
        wiki.add_menu('トップ', wiki.create_page_url(wiki.config('frontpage')), 999)
        wiki.add_menu('新規', wiki.create_url('action' => 'NEW'), 998, true) if accept_edit?(wiki)
        wiki.add_menu('編集', '', 997, true)
        wiki.add_menu(all_backups ? '履歴' : '差分', '', 996, true)
        wiki.add_menu('一覧', wiki.create_url('action' => 'LIST'), 995)
        wiki.add_menu('ソース', '', 700, true)
        wiki.add_menu('ヘルプ', wiki.create_page_url('Help'), 100)

        wiki.add_handler('',       'Plugin::Core::ShowPage')
        wiki.add_handler('NEW',    'Plugin::Core::NewPage')
        wiki.add_handler('LIST',   'Plugin::Core::ListPage')
        wiki.add_handler('EDIT',   'Plugin::Core::EditPage')
        wiki.add_handler('DIFF',   'Plugin::Core::Diff')
        wiki.add_handler('SOURCE', 'Plugin::Core::Source')

        wiki.add_hook('show', 'Plugin::Core::EditPage')
        wiki.add_hook('show', 'Plugin::Core::Diff')
        wiki.add_hook('show', 'Plugin::Core::Source')
        wiki.add_hook('save_before', 'Plugin::Core::SpamFilter')
        wiki.add_hook('save_after',  'Plugin::Core::SendMail')
        wiki.add_hook('delete',      'Plugin::Core::SendMail')

        wiki.add_editform_plugin('Plugin::Core::Template', 100)
        wiki.add_editform_plugin('Plugin::Core::EditHelper', 0)

        wiki.add_paragraph_plugin('include',     'Plugin::Core::Include',    'WIKI')
        wiki.add_paragraph_plugin('format_help', 'Plugin::Core::FormatHelp', 'WIKI')
        wiki.add_paragraph_plugin('paragraph',   'Plugin::Core::Paragraph',  'WIKI')
        wiki.add_inline_plugin('edit', 'Plugin::Core::Edit', 'HTML')
        wiki.add_inline_plugin('raw',  'Plugin::Core::Raw',  'HTML')
        wiki.add_block_plugin('pre', 'Plugin::Core::Pre',        'HTML')
        wiki.add_block_plugin('bq',  'Plugin::Core::Blockquote', 'HTML')

        install_farm(wiki)
      end

      def self.install_farm(wiki)
        wiki.add_admin_menu('WikiFarmの設定', wiki.create_url('action' => 'ADMINFARM'), 950,
                            'WikiFarmの動作に関する設定を行います。')
        wiki.add_admin_handler('ADMINFARM', 'Plugin::Core::AdminFarmHandler')
        return unless wiki.farm_is_enable

        wiki.add_paragraph_plugin('wiki_list', 'Plugin::Core::WikiList', 'HTML')
        wiki.add_handler('CREATE_WIKI', 'Plugin::Core::CreateWikiHandler')
        wiki.add_handler('REMOVE_WIKI', 'Plugin::Core::RemoveWikiHandler')
        wiki.add_menu('Farm', wiki.create_url('action' => 'CREATE_WIKI'), 993)
      end
      private_class_method :install_farm

      # 現在のユーザがページを作成できるかどうか
      def self.accept_edit?(wiki)
        login = wiki.get_login_info
        case wiki.config('accept_edit').to_i
        when 1 then true
        when 0 then !login.nil?
        when 2 then !login.nil? && login['type'].to_i.zero?
        else false
        end
      end
      private_class_method :accept_edit?
    end
  end
end
