# frozen_string_literal: true

require 'date'
require_relative '../calendar/month_table'
require_relative 'holidays'

module Plugin
  module Diary
    # １ヶ月分の日記のカレンダを作成するクラス
    class MonthTable
      WEEK       = Calendar::MonthTable::WEEK
      PAST_YEARS = 25 # 日付の選択欄に表示する過去の年数

      # holiday: 祝日ページの名前（なければnil）
      def initialize(wiki, name, holiday)
        @wiki    = wiki
        @name    = name
        @holiday = holiday if wiki.page_exists(holiday) && wiki.can_show(holiday)
      end

      # first: 表示する月の1日
      def html(first)
        return '日付がサポート範囲外です。' unless Calendar::MonthTable::YEARS.cover?(first.year)

        <<~HTML

          <div class="plugin-diary">
          <center><table class="diary-calendar">
          <col><colgroup span="5"><col>
          <thead><tr class="navi"><th colspan="7"><a href="#{list_url}">リスト</a></th></tr>
          <tr class="navi"><th colspan="7"><a href="#{month_url(first << 1)}">前の月&lt;&lt;</a> <a href="#{month_url(first)}">#{first.year}-#{first.month}</a> <a href="#{month_url(first >> 1)}">&gt;&gt;次の月</a></th></tr>
          <tr class="week">#{WEEK.map { |label| "<th>#{label}</th>" }.join}</tr>
          </thead>
          <tbody>
          #{days(first)}</tbody>
          </table>
          </center>
          #{form}</div>
        HTML
      end

      private

      def list_url
        @wiki.create_url('action' => 'DIARY-LIST', 'diaryname' => @name)
      end

      def month_url(date)
        params = { 'action' => 'DIARY', 'year' => date.year, 'month' => date.month, 'diaryname' => @name }
        params['holiday'] = @holiday if @holiday
        @wiki.create_url(params)
      end

      def days(first)
        holidays = Holidays.new(@holiday && @wiki.get_page(@holiday)).month(first)
        last     = first.next_month.prev_day
        cells    = ['<td></td>'] * first.wday + (first..last).map { |date| day(date, holidays[date.day]) }
        cells.each_slice(7).map { |week| "<tr>#{week.join}</tr>\n" }.join
      end

      def day(date, holidays)
        page = "#{@name}/#{date.year}-#{date.month}-#{date.day}"
        have = @wiki.page_exists(page) && @wiki.can_show(page)
        css  = [('today' if date == Date.today), ('have' if have), ('sunday' if date.sunday?),
                ('saturday' if date.saturday?), ('holiday' if holidays)].compact

        "<td#{" class=\"#{css.join(' ')}\"" if css.any?}>#{date.day}<br>" \
          "#{holidays&.map { |name| "#{Util.escape_html(name)}<br>" }&.join}" \
          "#{"<a href=\"#{@wiki.create_page_url(page)}\">#{Util.escape_html(title(page))}</a>" if have}</td>"
      end

      # 日記の先頭の見出し
      def title(page)
        @wiki.get_page(page)[/\A!+([^!\n].*)/, 1] || '[読む]'
      end

      # 日付を選択して日記を追加、表示するフォーム
      def form
        today = Date.today
        login = @wiki.get_login_info
        <<~HTML
          <div class="diary-calendar-bottom">
          <form method="post" action="#{@wiki.create_url}">
          #{select('year', (today.year - PAST_YEARS)..today.year, today.year)}
          /
          #{select('month', 1..12, today.month)}
          /
          #{select('day', [*('x' unless login), *1..31], login ? today.day : 'x')}
          #{buttons(login)}<input type="hidden" name="action" value="DIARY-ADD">
          <input type="hidden" name="diaryname" value="#{Util.escape_html(@name)}">
          #{"<input type=\"hidden\" name=\"holiday\" value=\"#{Util.escape_html(@holiday)}\">\n" if @holiday}</form>
          </div>
        HTML
      end

      def select(name, values, selected)
        options = values.map do |value|
          "<option value=\"#{value}\"#{' selected' if value == selected}>#{value}</option>"
        end
        "<select name=\"#{name}\">#{options.join}</select>"
      end

      def buttons(login)
        if login.nil?
          "<input type=\"submit\" value=\"表示\"><br>\n" \
            "日付を選択して表示ボタンをクリックするとジャンプできます。<br>\n" \
            "また、xを指定すると指定した年月の日記の一覧が表示されます。<br>\n"
        elsif login['type'].to_i.zero?
          "<input type=\"submit\" value=\"追加\">\n"
        end
      end
    end
  end
end
