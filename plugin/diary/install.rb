# frozen_string_literal: true

module Plugin
  module Diary
    # 1ページを1日とする日記を書くためのプラグインを提供します。
    class Install
      def self.install(wiki)
        wiki.add_handler('DIARY',      'Plugin::Diary::DiaryHandler')
        wiki.add_handler('DIARY-ADD',  'Plugin::Diary::DiaryHandler')
        wiki.add_handler('DIARY-LIST', 'Plugin::Diary::DiaryHandler')
        wiki.add_paragraph_plugin('diary',     'Plugin::Diary::Diary',     'HTML')
        wiki.add_paragraph_plugin('diarylist', 'Plugin::Diary::DiaryList', 'WIKI')
      end
    end
  end
end
