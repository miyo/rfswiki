# frozen_string_literal: true

module Plugin
  module Core
    # ページを編集するためのリンクを出力するインラインプラグイン
    #
    #   {{edit}}      表示中のページ
    #   {{edit Menu}} 指定したページ（メニューやヘッダ、フッタで使用する）
    class Edit
      def inline(wiki, page = nil)
        page = wiki.get_cgi.param('page') if page.to_s.empty?
        return '' unless wiki.can_modify_page(page)

        "[<a href=\"#{wiki.create_url('action' => 'EDIT', 'page' => page)}\">edit</a>]"
      end
    end
  end
end
