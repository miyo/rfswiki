# frozen_string_literal: true

module Plugin
  module Rename
    # ページの名称を変更するためのフォームを、編集画面に表示するプラグイン
    class RenameForm
      def editform(wiki)
        page = wiki.get_cgi.param('page')
        return unless wiki.page_exists(page)

        <<~HTML
          <h2>リネーム・コピー</h2><form method="post" action="#{wiki.create_url}">
            <input type="text" name="newpage" size="40" value="#{Util.escape_html(page)}">
            <br>
            <input type="radio"  id="do_move" name="do" value="move" checked><label for="do_move">リネーム</label>
            <input type="radio"  id="do_movewm" name="do" value="movewm"><label for="do_movewm">メッセージを残してリネーム</label>
            <input type="radio"  id="do_copy" name="do" value="copy"><label for="do_copy">コピー</label>
            <input type="submit" name="execute_rename" value=" 実行 ">
            <input type="hidden" name="action" value="RENAME">
            <input type="hidden" name="lastmodified" value="#{wiki.get_last_modified(page)}">
            <input type="hidden" name="page" value="#{Util.escape_html(page)}">
          </form>
        HTML
      end
    end
  end
end
