# frozen_string_literal: true

module Plugin
  module Core
    # ページを表示するアクションハンドラ
    class ShowPage
      def do_action(wiki)
        cgi = wiki.get_cgi
        cgi.set_param('page', wiki.config('frontpage')) if cgi.param('page').to_s.empty?
        page = cgi.param('page')

        # ページが存在しない場合は作成画面を表示する
        return wiki.call_handler('EDIT') unless wiki.page_exists(page)

        write_log(wiki, page)
        unless wiki.can_show(page)
          wiki.set_title('参照権限がありません')
          return wiki.error(403, '参照権限がありません。')
        end

        wiki.set_title(page)
        wiki.do_hook('show')
        wiki.process_wiki(wiki.get_page(page), true)
      end

      private

      # アクセスログの記録
      def write_log(wiki, page)
        return if wiki.config('log_dir').to_s.empty? || wiki.config('access_log_file').to_s.empty?

        client = %w[REMOTE_ADDR HTTP_REFERER HTTP_USER_AGENT].map do |name|
          ENV[name].to_s.empty? ? '-' : ENV[name].b
        end
        line = [Util.url_encode(page).b, Time.now.strftime('%Y/%m/%d %H:%M:%S').b, *client].join(' '.b)
        file = "#{wiki.config('log_dir')}/#{wiki.config('access_log_file')}"
        Util.with_lock(file) { File.binwrite(file, "#{line}\n", mode: 'a') }
      end
    end
  end
end
