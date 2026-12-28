# frozen_string_literal: true

module Plugin
  module Category
    # Wikiページをカテゴライズするためのプラグインを提供します。
    class Install
      def self.install(wiki)
        wiki.add_paragraph_plugin('category_list', 'Plugin::Category::CategoryList', 'HTML')
        wiki.add_inline_plugin('category', 'Plugin::Category::Category', 'HTML')
        wiki.add_handler('CATEGORY', 'Plugin::Category::CategoryHandler')

        # ページの保存時、削除時にキャッシュを更新
        wiki.add_hook('save_after', 'Plugin::Category::CategoryCache')
        wiki.add_hook('delete',     'Plugin::Category::CategoryCache')
      end
    end
  end
end
