# frozen_string_literal: true

require_relative '../../lib/posting'

module Plugin
  module Comment
    # コメントをページに書き込むアクションハンドラ
    class CommentHandler
      def do_action(wiki)
        cgi  = wiki.get_cgi
        page = cgi.param('page').to_s
        return wiki.error(403, 'ページの参照権限がありません。') unless wiki.can_show(page)
        return wiki.error(404, 'ページが存在しません。') unless wiki.page_exists(page)

        name    = Posting.line_param(wiki, 'name')
        message = Posting.line_param(wiki, 'message')
        if cgi.submitted?('message') && !message.empty?
          Posting.remember_name(wiki, name) unless name.empty?
          name = '名無しさん' if name.empty?
          add_comment(wiki, page, Posting.to_fswiki(wiki, message), Posting.to_fswiki(wiki, name))
        end
        wiki.redirect(page)
      end

      private

      def add_comment(wiki, page, message, name)
        option  = wiki.get_cgi.param('option')
        count   = wiki.get_cgi.param('count').to_i
        comment = "*#{message} - #{name} (#{Util.format_date(Time.now)})\n"

        Posting.update_page(wiki, page) do |source|
          if option == 'tail'
            source.split("\n").map { |line| "#{line}\n" }.join + comment if footer_comment?(wiki)
          else
            Posting.replace_plugin_line(source, 'comment', count) do |line|
              option == 'reverse' ? "#{line}\n#{comment}" : "#{comment}#{line}\n"
            end
          end
        end
      end

      # 任意のページに書き込まれないよう、フッタにフォームがある場合だけ末尾への追加を許可する
      def footer_comment?(wiki)
        !Posting.replace_plugin_line(wiki.get_page('Footer'), 'comment', 1) { |line| line }.nil?
      end
    end
  end
end
