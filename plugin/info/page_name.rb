# frozen_string_literal: true

module Plugin
  module Info
    # 表示中のページのページ名を表示します。
    #
    #   ページ名：{{pagename}}
    class PageName
      def inline(wiki)
        wiki.get_cgi.param('page')
      end
    end
  end
end
