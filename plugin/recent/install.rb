# frozen_string_literal: true

module Plugin
  module Recent
    # 更新日時順にページを一覧表示するためのプラグインを提供します。
    class Install
      def self.install(wiki)
        wiki.add_paragraph_plugin('recent',     'Plugin::Recent::Recent',     'WIKI')
        wiki.add_paragraph_plugin('recentdays', 'Plugin::Recent::RecentDays', 'WIKI')
      end
    end
  end
end
