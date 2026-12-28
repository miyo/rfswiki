# frozen_string_literal: true

module Plugin
  module Info
    # 表示中のページの最終更新時間を表示します。
    #
    # 引数にページ名を渡すこともできます。
    #
    #   {{lastmodified ページ名(省略可)}}
    class LastModified
      def inline(wiki, page = nil)
        page = wiki.get_cgi.param('page') if page.to_s.empty?
        return '' unless wiki.page_exists(page)

        "最終更新時間：#{Util.format_date(wiki.get_last_modified2(page))}"
      end
    end
  end
end
