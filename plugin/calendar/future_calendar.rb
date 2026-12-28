# frozen_string_literal: true

require_relative 'day_pages'

module Plugin
  module Calendar
    # calendarプラグインで作成したページのうち、当日以降の日付のページ内容を表示します。
    #
    #   {{futurecalendar カレンダ名}}
    #
    # デフォルトでは１件のみ表示しますが、表示件数を指定することもできます。
    #
    #   {{futurecalendar カレンダ名,表示件数}}
    #
    # 表示件数の後ろに+記号を付け加えることで、
    # 今日のページ内容を表示しないこともできます。
    #
    #   {{futurecalendar カレンダ名,表示件数+}}
    #
    # 段落名を指定することで、各ページの一部分だけを表示することもできます。
    # 各ページに「概要」という名前のセクションを用意しておき、
    # 一覧では「概要」だけを表示するといったように使います。
    #
    #   {{futurecalendar カレンダ名,[表示件数[+]],段落名}}
    class FutureCalendar
      def paragraph(wiki, name = nil, count = nil, section = nil)
        return Util.paragraph_error('カレンダ名が指定されていません。', 'WIKI') if name.to_s.empty?

        DayPages.future(wiki, name, count, section)
      end
    end
  end
end
