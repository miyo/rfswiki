# frozen_string_literal: true

module Plugin
  module Bbs
    # Wikiページを掲示板として使用するためのプラグインを提供します。
    class Install
      def self.install(wiki)
        wiki.add_handler('BBS', 'Plugin::Bbs::BBSHandler')
        wiki.add_paragraph_plugin('bbs', 'Plugin::Bbs::BBS', 'HTML')
        wiki.add_handler('BBS2', 'Plugin::Bbs::BBS2Handler')
        wiki.add_paragraph_plugin('bbs2',     'Plugin::Bbs::BBS2',     'HTML')
        wiki.add_paragraph_plugin('bbs2list', 'Plugin::Bbs::BBS2List', 'WIKI')
      end
    end
  end
end
