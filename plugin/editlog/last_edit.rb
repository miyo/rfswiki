# frozen_string_literal: true

require_relative 'edit_log'

module Plugin
  module Editlog
    # ページの最終更新者と更新日時を表示します。
    #
    #   {{lastedit 表示件数,ページ名}}
    #
    # 件数を省略すると最後の１件を表示します。
    # ページ名を省略すると現在表示されているページの最終更新者と更新日時を表示します。
    class LastEdit
      def paragraph(wiki, max = nil, page = nil)
        page = wiki.get_cgi.param('page') if page.to_s.empty?
        return Util.paragraph_error('ページの参照権限がありません。', 'WIKI') unless wiki.can_show(page)

        name    = Util.url_encode(page)
        entries = EditLog.entries(wiki).select { |entry| entry.page == name }
        return '更新履歴はありません。' if entries.empty?

        entries.each_with_index.sort_by { |entry, index| [-entry.epoch, -index] }
               .first([max.to_i, 1].max).map do |entry, _|
          user = " by #{entry.id}" unless entry.id.empty?
          "*[#{entry.action}] #{entry.date} #{entry.time}#{user}\n"
        end.join
      end
    end
  end
end
