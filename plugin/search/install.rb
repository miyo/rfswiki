# frozen_string_literal: true

module Plugin
  module Search
    # Wikiページの検索機能を提供します。
    class Install
      def self.install(wiki)
        wiki.add_menu('検索', wiki.create_url('action' => 'SEARCH'), 200, true)
        wiki.add_handler('SEARCH', 'Plugin::Search::SearchHandler')
        wiki.add_paragraph_plugin('search', 'Plugin::Search::SearchForm', 'HTML')
      end
    end
  end
end
