# frozen_string_literal: true

module Plugin
  module Diary
    # 祝日ページに書かれている祝日
    class Holidays
      # source: 祝日ページのソース（祝日を表示しない場合はnil）
      def initialize(source)
        @source = source
      end

      # firstの月の祝日（日 => 祝日名の配列）。日曜日と重なった祝日の後の、
      # 祝日でない最初の日は振替休日にする。
      def month(first)
        return {} if @source.nil?

        substitute = false
        (first..first.next_month.prev_day).each_with_object({}) do |date, result|
          names = names(date)
          if names.any?
            substitute ||= date.sunday?
          elsif substitute
            names      = ['振替休日']
            substitute = false
          end
          result[date.day] = names if names.any?
        end
      end

      private

      def names(date)
        month_day = "#{date.month}-#{date.day}"
        ["#{date.year}-#{month_day}", month_day].filter_map { |text| @source[/\*#{text}[ \t]+(.+)/, 1]&.strip }
      end
    end
  end
end
