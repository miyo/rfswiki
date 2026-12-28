# frozen_string_literal: true

module Plugin
  module Calendar
    # カレンダの表示や日付ごとにページを作成、表示するためのプラグインを提供します。
    class Install
      def self.install(wiki)
        wiki.add_handler('CALENDAR', 'Plugin::Calendar::CalendarHandler')
        wiki.add_paragraph_plugin('calendar',       'Plugin::Calendar::Calendar',       'HTML')
        wiki.add_paragraph_plugin('recentcalendar', 'Plugin::Calendar::RecentCalendar', 'WIKI')
        wiki.add_paragraph_plugin('futurecalendar', 'Plugin::Calendar::FutureCalendar', 'WIKI')
        wiki.add_paragraph_plugin('monthcalendar',  'Plugin::Calendar::MonthCalendar',  'WIKI')
      end
    end
  end
end
