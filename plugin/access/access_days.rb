# frozen_string_literal: true

require_relative 'access_log'

module Plugin
  module Access
    # アクセス数の多い順にページ名を日毎に表示します。
    #
    # 引数で、1日あたりの表示件数と、表示する日数を指定できます。
    #
    #   {{accessdays 5(上位x件),5(y日分)}}
    #
    # デフォルトは5件、5日です。
    class AccessDays
      def paragraph(wiki, max = nil, days = nil)
        max    = max.to_s.empty? ? 5 : max.to_i
        days   = days.to_s.empty? ? 5 : days.to_i
        counts = Hash.new { |hash, date| hash[date] = Hash.new(0) }
        AccessLog.each(wiki) do |page, date|
          counts[date][page] += 1 if date.match?(%r{\A\d{4}/\d{2}/\d{2}\z}n)
        end

        dates = counts.keys.sort.reverse
        dates = dates.first(days) if days.positive?
        dates.map do |date|
          items = AccessLog.ranking(wiki, counts[date], max).map { |page, count| "*[[#{page}]](#{count})\n" }
          "'''#{date.gsub('/0', '/')}'''\n#{items.join}"
        end.join
      end
    end
  end
end
