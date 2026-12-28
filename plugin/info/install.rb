# frozen_string_literal: true

module Plugin
  module Info
    # ページの更新日時、アウトラインなどの情報を表示するための
    # プラグインを提供します。
    class Install
      def self.install(wiki)
        wiki.add_inline_plugin('counter',      'Plugin::Info::Counter',      'WIKI')
        wiki.add_inline_plugin('lastmodified', 'Plugin::Info::LastModified', 'WIKI')
        wiki.add_inline_plugin('pagename',     'Plugin::Info::PageName',     'WIKI')
        wiki.add_paragraph_plugin('outline',    'Plugin::Info::Outline',    'HTML')
        wiki.add_paragraph_plugin('todayslink', 'Plugin::Info::TodaysLink', 'HTML')
        wiki.add_paragraph_plugin('pluginhelp', 'Plugin::Info::PluginHelp', 'HTML')
        wiki.add_handler('PLUGINHELP', 'Plugin::Info::PluginHelpHandler')
      end
    end
  end
end
