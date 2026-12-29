# frozen_string_literal: true

require_relative 'page_list'

module Plugin
  module Diary
    # diaryプラグインやcalendarプラグインで作成したページを、10件ずつの一覧で表示します。
    #
    #   {{diarylist 日記名}}
    #
    # 一覧には、日付、タイトル（先頭の見出し）、本文の先頭部分が表示されます。
    class DiaryList
      def paragraph(wiki, name = nil)
        return Util.paragraph_error('日記名が指定されていません。', 'WIKI') if name.to_s.empty?

        PageList.source(wiki, name, 0)
      end
    end
  end
end
