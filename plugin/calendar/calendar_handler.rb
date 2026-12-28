# frozen_string_literal: true

require_relative 'day_pages'
require_relative 'month_table'

module Plugin
  module Calendar
    # １ヶ月分のカレンダと、日付ごとのページの内容を表示するアクションハンドラ
    class CalendarHandler
      def do_action(wiki)
        name, year, month, template = %w[name year month template].map { |key| wiki.get_cgi.param(key).to_s }
        unless !name.empty? && year.match?(/\A\d{1,4}\z/) && month.match?(/\A(?:0?[1-9]|1[0-2])\z/)
          return wiki.error(400, 'パラメータが不正です。')
        end

        year, month = year.to_i, month.to_i
        template    = nil unless wiki.page_exists(template)
        wiki.set_title("#{name}/#{year}-#{month}")
        "#{MonthTable.new(wiki, name, template).html(Date.new(year, month, 1))}" \
          "#{wiki.process_wiki(DayPages.month(wiki, name, year, month))}"
      end
    end
  end
end
