# frozen_string_literal: true

require_relative '../../lib/posting'

module Plugin
  module Todo
    # チェックされたToDoを「済」に変更するアクションハンドラ
    class ToDoHandler
      def do_action(wiki)
        cgi    = wiki.get_cgi
        page   = cgi.param('page') # 保存すると、パラメータが保存したページの名前に変わる
        source = cgi.param('source').to_s
        if cgi.submitted?('source')
          return wiki.error(404, 'ページが存在しません。') unless wiki.page_exists(source)
          return wiki.error(403, 'ページの編集は許可されていません。') unless wiki.can_modify_page(source)

          finish(wiki, source, cgi.param_names.grep(/\Atodo\.\d+\z/).map { |name| cgi.param(name) })
        end
        wiki.redirect(page)
      end

      private

      def finish(wiki, source, actions)
        return if actions.empty?

        Posting.update_page(wiki, source) do |content|
          actions.inject(content) do |text, action|
            text.sub(/^\*[ \t]*(\d+)[ \t]+#{Regexp.escape(action)}$/) { "* 済 #{$1} #{action}" }
          end
        end
      end
    end
  end
end
