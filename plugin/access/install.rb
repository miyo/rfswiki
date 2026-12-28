# frozen_string_literal: true

module Plugin
  module Access
    # アクセス数の多い順にページの一覧を表示するプラグインを提供します。
    class Install
      def self.install(wiki)
        wiki.add_paragraph_plugin('access',     'Plugin::Access::Access',     'WIKI')
        wiki.add_paragraph_plugin('accessdays', 'Plugin::Access::AccessDays', 'WIKI')
      end
    end
  end
end
