# frozen_string_literal: true

require_relative 'access_log'

module Plugin
  module Access
    # アクセス数の多い順にページ名を一覧表示します。
    #
    # 引数で表示件数を指定できます。
    #
    #   {{access 5}}
    #
    # サイドバーに入れる場合など、縦に表示することもできます。
    #
    #   {{access 5,v}}
    class Access
      def paragraph(wiki, max = nil, way = nil)
        way, max = max, nil if %w[v V h H].include?(max)
        counts = Hash.new(0)
        AccessLog.each(wiki) { |page, _| counts[page] += 1 }

        items = AccessLog.ranking(wiki, counts, max.to_i).map { |page, count| "[[#{page}]] (#{count})" }
        return items.join(' / ') if way.to_s.empty? || way.casecmp?('h')

        items.map { |item| "*#{item}\n" }.join
      end
    end
  end
end
