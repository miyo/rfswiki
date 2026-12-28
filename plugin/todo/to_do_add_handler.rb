# frozen_string_literal: true

require_relative '../../lib/posting'

module Plugin
  module Todo
    # ToDoを追加するアクションハンドラ
    class ToDoAddHandler
      def do_action(wiki)
        cgi      = wiki.get_cgi
        page     = cgi.param('page')
        target   = cgi.param('dist').to_s
        priority = Posting.line_param(wiki, 'priority')
        action   = Posting.line_param(wiki, 'dothing')

        if cgi.submitted?('dist') && Util.check_numeric(priority) && !action.empty?
          return wiki.error(404, 'ページが存在しません。') unless wiki.page_exists(target)
          return wiki.error(403, 'ページの編集は許可されていません。') unless wiki.can_modify_page(target)

          action = Posting.to_fswiki(wiki, action)
          Posting.update_page(wiki, target) { |source| add(source, priority, action) }
        end
        wiki.redirect(page)
      end

      private

      def add(source, priority, action)
        line = "* #{priority} #{action}"
        same = /^\*[ \t]*\d+[ \t]+#{Regexp.escape(action)}$/
        # 同じ行動がすでにある場合は優先度だけを変更する
        return source.sub(same) { line } if source.match?(same)
        return source.sub('{{todoadd}}') { "#{line}\n{{todoadd}}" } if source.include?('{{todoadd}}')

        "#{source.chomp}\n#{line}\n"
      end
    end
  end
end
