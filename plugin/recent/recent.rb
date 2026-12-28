# frozen_string_literal: true

module Plugin
  module Recent
    # 最近更新されたページを一覧表示します。
    #
    # 引数で表示件数を指定できます。
    #
    #   {{recent 5}}
    #
    # 縦に表示することもできます。
    #
    #   {{recent 5,v}}
    #
    # 日付ごとに一覧表示するにはrecentdaysプラグインを使用します。
    class Recent
      def paragraph(wiki, max = nil, way = nil)
        way, max = max, nil if %w[v V h H].include?(max)
        links = wiki.get_page_list(sort: 'last_modified', permit: 'show', max: max.to_i)
                    .map { |page| "[[#{page}]]" }
        return links.join(' / ') if way.to_s.empty? || way.casecmp?('h')

        links.map { |link| "*#{link}\n" }.join
      end
    end
  end
end
