# frozen_string_literal: true

module Plugin
  module Access
    # アクセスログを集計する関数
    module AccessLog
      module_function

      # ログの各行の [ページ名, 日付] をブロックに渡す
      def each(wiki)
        file = "#{wiki.config('log_dir')}/#{wiki.config('access_log_file')}"
        return unless File.file?(file)

        names = Hash.new { |hash, key| hash[key] = Util.url_decode(key) }
        File.foreach(file, mode: 'rb') do |line|
          page, date = line.split(' ')
          yield names[page], date if date
        end
      end

      # { ページ名 => 回数 } から、参照できるページを回数の多い順に取り出す。
      # maxが0以下なら件数を制限しない。
      def ranking(wiki, counts, max)
        pages = counts.sort_by { |page, count| [-count, Util.to_euc(page)] }.lazy
                      .select { |page, _| wiki.page_exists(page) && wiki.can_show(page) }
        max.positive? ? pages.first(max) : pages.to_a
      end
    end
  end
end
