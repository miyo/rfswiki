# frozen_string_literal: true

module Plugin
  module Amazon
    # 指定した書籍の書影をamazonから取得して表示し、amazonの書評ページへリンクをはります。
    class Install
      def self.install(wiki)
        wiki.add_inline_plugin('amazon', 'Plugin::Amazon::Amazon', 'HTML')
      end
    end
  end
end
