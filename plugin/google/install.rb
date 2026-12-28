# frozen_string_literal: true

module Plugin
  module Google
    # Googleの検索ボックスを表示する機能を提供します。
    class Install
      def self.install(wiki)
        wiki.add_paragraph_plugin('google', 'Plugin::Google::Google', 'HTML')
      end
    end
  end
end
