# frozen_string_literal: true

module Plugin
  module Footnote
    # 脚注を書く為のプラグインです。
    class Install
      def self.install(wiki)
        wiki.add_inline_plugin('fn', 'Plugin::Footnote::Footnote', 'HTML')
        wiki.add_paragraph_plugin('footnote_list', 'Plugin::Footnote::FootnoteList', 'HTML')
        wiki.add_hook('footnote', 'Plugin::Footnote::FootnoteList')
      end
    end
  end
end
