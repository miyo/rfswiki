# frozen_string_literal: true

module Plugin
  module Attach
    # 編集画面に添付ファイルのフォームを表示するプラグイン
    class AttachForm
      def editform(wiki)
        return unless wiki.page_exists(wiki.get_cgi.param('page'))

        "<h2>添付ファイル</h2>\n" \
          "<p>#{wiki.process_wiki('{{files}}')}</p>\n" \
          "#{wiki.process_wiki('{{attach}}')}"
      end
    end
  end
end
