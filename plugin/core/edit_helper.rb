# frozen_string_literal: true

module Plugin
  module Core
    # 編集画面にヘルプ（EditHelperページ）を表示するプラグイン
    class EditHelper
      def editform(wiki)
        if !Util.handyphone? && wiki.page_exists('EditHelper')
          wiki.process_wiki(wiki.get_page('EditHelper'))
        else
          "<div>[<a href=\"#{wiki.create_page_url('Help')}\" target=\"_blank\">ヘルプ</a>]</div>"
        end
      end
    end
  end
end
