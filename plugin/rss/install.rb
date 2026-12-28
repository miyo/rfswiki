# frozen_string_literal: true

module Plugin
  module Rss
    # RSSの生成機能を提供します。
    class Install
      def self.install(wiki)
        maker = wiki.config('rss_version').to_s == '1' ? 'Plugin::Rss::RSSMaker10' : 'Plugin::Rss::RSSMaker'
        wiki.add_menu('RSS', wiki.create_url('action' => 'RSS'), 50, true)
        wiki.add_handler('RSS', maker)
        wiki.add_hook('initialize', maker)
        wiki.add_paragraph_plugin('rss', 'Plugin::Rss::RSS', 'HTML')
      end
    end
  end
end
