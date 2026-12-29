# frozen_string_literal: true

require_relative '../calendar/day_pages'
require_relative 'month_table'
require_relative 'page_list'

module Plugin
  module Diary
    # 日記のカレンダと一覧の表示、選択された日付への移動を行うアクションハンドラ
    class DiaryHandler
      def do_action(wiki)
        cgi  = wiki.get_cgi
        name = cgi.param('diaryname').to_s
        return invalid(wiki) if name.empty?

        case cgi.param('action')
        when 'DIARY-LIST'
          wiki.set_title("#{name}のリスト")
          wiki.process_wiki(PageList.source(wiki, name, cgi.param('pagenum').to_s[/\A\d{1,9}\z/].to_i))
        when 'DIARY-ADD'
          cgi.param('day') == 'x' ? show_month(wiki, name) : move(wiki, name)
        else
          show_month(wiki, name)
        end
      end

      private

      def invalid(wiki)
        wiki.error(400, 'パラメータが不正です。')
      end

      # 1か月分のカレンダと日記の内容
      def show_month(wiki, name)
        year, month = numbers(wiki, 'year', 'month')
        return invalid(wiki) unless year && Date.valid_date?(year, month, 1)

        wiki.set_title("#{name}/#{year}-#{month}")
        "#{MonthTable.new(wiki, name, wiki.get_cgi.param('holiday')).html(Date.new(year, month, 1))}" \
          "#{wiki.process_wiki(Calendar::DayPages.month(wiki, name, year, month))}"
      end

      # 選択された日付のページに移動する（ページがなければ編集画面になる）
      def move(wiki, name)
        date = numbers(wiki, 'year', 'month', 'day')
        return invalid(wiki) unless date && Date.valid_date?(*date)

        wiki.redirect("#{name}/#{date.join('-')}")
      end

      # 日付のパラメータを整数にする（不正な値があればnil）
      def numbers(wiki, *keys)
        values = keys.map { |key| wiki.get_cgi.param(key).to_s }
        return unless values.all? { |value| value.match?(/\A\d{1,4}\z/) }

        values = values.map(&:to_i)
        values unless values.include?(0)
      end
    end
  end
end
