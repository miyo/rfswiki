# frozen_string_literal: true

require 'date'

module Plugin
  module Calendar
    # 日付ごとのページ（カレンダ名/年-月-日）の内容を一覧表示するための関数
    module DayPages
      module_function

      # １か月分（新しい日付順）のWikiソース
      def month(wiki, name, year, month)
        31.downto(1).filter_map do |day|
          page = "#{name}/#{year}-#{month}-#{day}"
          source(page) if wiki.page_exists(page) && wiki.can_show(page)
        end.join
      end

      # 当日以前の最新count件のWikiソース。countは「件数」または「件数+」（当日を除く）
      # という形式の文字列で、sectionを指定すると、その段落だけを取り込む。
      def recent(wiki, name, count, section)
        days = load_days(wiki, name).select { |date, _| date <= base_day(count, -1) }.sort_by { |date, _| date }.reverse
        sources(wiki, days, count, section)
      end

      # 当日以降の直近count件のWikiソース
      def future(wiki, name, count, section)
        days = load_days(wiki, name).select { |date, _| date >= base_day(count, 1) }.sort_by { |date, _| date }
        sources(wiki, days, count, section)
      end

      def base_day(count, step)
        count.to_s.include?('+') ? Date.today + step : Date.today
      end
      private_class_method :base_day

      # [日付, ページ名] の一覧
      def load_days(wiki, name)
        pattern = %r{\A#{Regexp.escape(name)}/(\d{1,4})-(\d{1,2})-(\d{1,2})\z}
        wiki.get_page_list.filter_map do |page|
          date = pattern.match(page)&.captures&.map(&:to_i)
          [Date.new(*date), page] if date && Date.valid_date?(*date)
        end
      end
      private_class_method :load_days

      def sources(wiki, days, count, section)
        limit = count.to_s[/\d+/].to_i
        days.lazy.map(&:last).select { |page| wiki.can_show(page) }.first(limit.zero? ? 1 : limit)
            .map { |page| source(page, section) }.join
      end
      private_class_method :sources

      def source(page, section = nil)
        date = page.split('/').last
        "{{paragraph 3,[[#{date}|#{page}]]}}\n" \
          "{{include #{page}#{",#{section}" unless section.to_s.empty?}}}\n"
      end
      private_class_method :source
    end
  end
end
