# frozen_string_literal: true

module Plugin
  module Comment
    # Wikiページに１行コメントを書き込むためのプラグインを提供します。
    class Install
      def self.install(wiki)
        wiki.add_paragraph_plugin('comment', 'Plugin::Comment::Comment', 'HTML')
        wiki.add_handler('COMMENT', 'Plugin::Comment::CommentHandler')
      end
    end
  end
end
