# frozen_string_literal: true

module Plugin
  module Recent
    # 最近更新されたページを日付ごとに一覧表示します。
    #
    # 引数で表示日数を指定します。
    #
    #   {{recentdays 10}}
    #
    # 引数を省略した場合は5日分を出力します。
    class RecentDays
      def paragraph(wiki, max = nil)
        max = max.to_s.empty? ? 5 : max.to_i
        wiki.get_page_list(sort: 'last_modified', permit: 'show')
            .chunk { |page| Time.at(wiki.get_last_modified2(page).to_i).strftime('%Y/%-m/%-d') }
            .first([max, 0].max)
            .map { |date, pages| "'''#{date}'''\n#{pages.map { |page| "*[[#{page}]]\n" }.join}" }
            .join
      end
    end
  end
end
