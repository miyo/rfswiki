# frozen_string_literal: true

module Plugin
  module Format
    # FSWiki以外のWikiの文法で編集を行うためのプラグインです。
    class Install
      def self.install(wiki)
        wiki.add_paragraph_plugin('select_format', 'Plugin::Format::FormatSelector', 'HTML')
        wiki.add_handler('CHANGE_FORMAT', 'Plugin::Format::FormatSelector')

        wiki.add_format_plugin('FSWiki',   'Plugin::Format::FSWikiFormat')
        wiki.add_format_plugin('YukiWiki', 'Plugin::Format::YukiWikiFormat')
        wiki.add_format_plugin('Hiki',     'Plugin::Format::HikiFormat')
        wiki.add_format_plugin('WalWiki',  'Plugin::Format::WalWikiFormat')
      end
    end
  end
end
