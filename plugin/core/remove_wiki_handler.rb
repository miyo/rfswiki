# frozen_string_literal: true

require_relative 'wiki_list'

module Plugin
  module Core
    # 子Wikiを削除するアクションハンドラ（WikiFarmを使用する設定の場合のみ有効）
    class RemoveWikiHandler
      def do_action(wiki)
        wiki.set_title('Wikiの削除')
        unless WikiList.permitted?(wiki, 'remove')
          return wiki.error(403, 'Wikiの削除は許可されていません。')
        end

        path = wiki.get_cgi.param('path').to_s
        unless path.start_with?('/') && wiki.wiki_exists(path[1..])
          return wiki.error(404, 'Wikiが存在しません。')
        end
        return confirm(wiki, path) unless wiki.get_cgi.submitted?('exec_delete')

        wiki.remove_wiki(path)
        "<p>#{path}を削除しました。</p>"
      end

      private

      def confirm(wiki, path)
        <<~HTML
          <p><a href="#{wiki.config('script_name')}#{path}">#{path}</a>を削除してよろしいですか？</p>
          <form action="#{wiki.create_url}" method="POST">
            <input type="submit" name="exec_delete" value="削除">
            <input type="hidden" name="action" value="REMOVE_WIKI">
            <input type="hidden" name="path" value="#{path}">
          </form>
        HTML
      end
    end
  end
end
