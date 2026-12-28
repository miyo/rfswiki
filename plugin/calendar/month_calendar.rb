# frozen_string_literal: true

require_relative 'day_pages'

module Plugin
  module Calendar
    # calendarプラグインで作成したページのうち、１ヶ月分のページ内容を一覧表示します。
    #
    #   {{monthcalendar カレンダ名}}
    #
    # デフォルトでは当月の一覧を表示しますが、年月を指定することもできます。
    #
    #   {{monthcalendar カレンダ名,年,月}}
    class MonthCalendar
      def paragraph(wiki, name = nil, year = nil, month = nil)
        return Util.paragraph_error('カレンダ名が指定されていません。', 'WIKI') if name.to_s.empty?

        today = Date.today
        year, month = today.year, today.month if year.nil? || month.nil?
        DayPages.month(wiki, name, year.to_i, month.to_i)
      end
    end
  end
end
