# frozen_string_literal: true

module Plugin
  module Attach
    # ファイルを添付するためのフォームを表示します。
    #
    #   {{attach}}
    #
    # 添付したファイルはフォームの上に一覧表示されます。
    # 同じファイルを添付すると複数表示されてしまうのはご愛嬌です。
    # nolistオプションをつけると一覧表示を行いません。
    #
    #   {{attach nolist}}
    class Attach
      def initialize
        @counts = Hash.new(0) # ページごとの、これまでに表示したフォームの数
      end

      def paragraph(wiki, option = nil)
        page  = wiki.get_cgi.param('page').to_s
        # 添付したファイルへのリンクを追加する位置（何番目のフォームか）
        count = option == 'nolist' ? nil : @counts[page] += 1
        <<~HTML
          <form action="#{wiki.create_url}" method="post" enctype="multipart/form-data">
            <input type="file" name="file">
            <input type="submit" name="UPLOAD" value=" 添 付 ">
            <input type="hidden" name="page" value="#{Util.escape_html(page)}">
            <input type="hidden" name="action" value="ATTACH">
          #{"  <input type=\"hidden\" name=\"count\" value=\"#{count}\">\n" if count}</form>
        HTML
      end
    end
  end
end
