# frozen_string_literal: true

require_relative '../calendar/day_pages'

module Plugin
  module Diary
    # 日記の一覧を作成するための関数
    module PageList
      PER_PAGE       = 10
      SUMMARY_LENGTH = 40 # 本文の先頭部分の長さ（半角文字の数）

      module_function

      # number番目（0～）の画面の一覧のWikiソース。新しい日付順に表示する。
      def source(wiki, name, number)
        pages = Calendar::DayPages.load_days(wiki, name).select { |_, page| wiki.can_show(page) }
                                  .sort.reverse.map(&:last)
        last   = [(pages.size - 1) / PER_PAGE, 0].max
        number = number.clamp(0, last)
        rows   = pages.slice(number * PER_PAGE, PER_PAGE).map { |page| row(wiki, page) }
        "#{navigation(wiki, name, number, last)}\n,日付,タイトル,概要\n#{rows.join}"
      end

      def navigation(wiki, name, number, last)
        link = lambda do |label, target|
          url = wiki.create_url('action' => 'DIARY-LIST', 'diaryname' => name, 'pagenum' => target)
          "[#{label}|#{url}]"
        end
        items = [link.call('最後', 0),
                 number.positive? ? link.call('次<<', number - 1) : '次<<',
                 number < last ? link.call('>>前', number + 1) : '>>前',
                 link.call('最初', last)]
        ",#{items.join(',')}\n"
      end
      private_class_method :navigation

      def row(wiki, page)
        # 一覧の中でプラグインを実行しないように取り除く
        content = wiki.get_page(page).gsub(/\{\{.*?\}\}/m, '')
        date    = page.split('/').last
        match   = /\A\s*!+([^!\n].*)/.match(content)
        return ",[[#{date}|#{page}]],[notitle],\n" if match.nil?

        ",[[#{date}|#{page}]],#{quote(match[1])},#{quote("#{summary(match.post_match)}...")}\n"
      end
      private_class_method :row

      def quote(text)
        "\"#{text.gsub('"', '""')}\""
      end
      private_class_method :quote

      def summary(text)
        length = 0
        text.strip.gsub(/\s*\n\s*/, ' ').each_char.take_while do |char|
          (length += char.ascii_only? ? 1 : 2) <= SUMMARY_LENGTH
        end.join
      end
      private_class_method :summary
    end
  end
end
