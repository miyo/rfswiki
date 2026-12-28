# frozen_string_literal: true

module Plugin
  module Vote
    # 簡易投票フォームの表示を行います。
    class Install
      def self.install(wiki)
        wiki.add_paragraph_plugin('vote', 'Plugin::Vote::Vote', 'HTML')
        wiki.add_handler('VOTE', 'Plugin::Vote::VoteHandler')
      end
    end
  end
end
