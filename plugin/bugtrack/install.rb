# frozen_string_literal: true

module Plugin
  module Bugtrack
    # バグトラック機能を実現するプラグインを提供します。
    class Install
      def self.install(wiki)
        wiki.add_paragraph_plugin('bugtrack', 'Plugin::Bugtrack::BugTrack', 'HTML')
        wiki.add_paragraph_plugin('buglist',  'Plugin::Bugtrack::BugList',  'HTML')
        wiki.add_paragraph_plugin('bugstate', 'Plugin::Bugtrack::BugState', 'HTML')
        wiki.add_handler('BUG_POST',  'Plugin::Bugtrack::BugTrackHandler')
        wiki.add_handler('BUG_STATE', 'Plugin::Bugtrack::BugStateHandler')
      end
    end
  end
end
