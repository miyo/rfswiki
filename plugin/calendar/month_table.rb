# frozen_string_literal: true

require 'date'

module Plugin
  module Calendar
    # １ヶ月分のカレンダの表を作成するクラス
    class MonthTable
      # 検索エンジンの巡回が無限に続かないよう、表示できる年を制限する
      YEARS = (1971..2099).freeze
      WEEK  = %w[日 月 火 水 木 金 土].freeze

      def initialize(wiki, name, template)
        @wiki     = wiki
        @name     = name
        @template = template # 新しいページの見本（なければnil）
      end

      # first: 表示する月の1日
      def html(first, id = nil)
        return '日付がサポート範囲外です。' unless YEARS.cover?(first.year)

        <<~HTML

          <div class="plugin-calendar"#{" id=\"#{id}\"" if id}>
          <table class="calendar" summary="calendar">
          <tr><td class="image" colspan="7"></td></tr>
          <tr>
            <td class="calendar-prev-month" colspan="2"><a href="#{month_url(first << 1)}">&lt;&lt;</a></td>
            <td class="calendar-current-month" colspan="3"><a href="#{month_url(first)}">#{first.year}-#{first.month}</a></td>
            <td class="calendar-next-month" colspan="2"><a href="#{month_url(first >> 1)}">&gt;&gt;</a></td>
          </tr>
          <tr>
          #{week_header}</tr>
          #{days(first)}</table>
          </div>
        HTML
      end

      private

      def month_url(date)
        params = { 'action' => 'CALENDAR', 'year' => date.year, 'month' => date.month, 'name' => @name }
        params['template'] = @template if @template
        @wiki.create_url(params)
      end

      def week_header
        WEEK.each_with_index.map do |label, index|
          type = { 0 => 'sunday', 6 => 'saturday' }.fetch(index, 'weekday')
          "  <td class=\"calendar-#{type}\">#{label}</td>\n"
        end.join
      end

      def days(first)
        blank = "  <td class=\"calendar-day\"></td>\n"
        last  = first.next_month.prev_day
        cells = [blank] * first.wday + (first..last).map { |date| day(date) } + [blank] * (6 - last.wday)
        cells.each_slice(7).map { |week| "<tr>\n#{week.join}</tr>\n" }.join
      end

      def day(date)
        page   = "#{@name}/#{date.year}-#{date.month}-#{date.day}"
        have   = @wiki.page_exists(page) && @wiki.can_show(page)
        params = { 'page' => page }
        params['template'] = @template if @template && !have

        css = ['calendar-day', ('today' if date == Date.today), ('have' if have)].compact.join(' ')
        "  <td class=\"#{css}\"><a href=\"#{@wiki.create_url(params)}\">#{date.day}</a></td>\n"
      end
    end
  end
end
