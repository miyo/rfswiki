# frozen_string_literal: true

require_relative 'attached_files'

module Plugin
  module Admin
    # 削除されたページを記録し、復元または完全な削除を行うアクションハンドラ
    class AdminDeletedPageHandler
      DELETED_FILE = 'deleted.dat' # 「ページ名<タブ>削除時刻」の一覧

      # ページの削除時に呼び出されるフック
      def hook(wiki, _name)
        line = "#{wiki.get_cgi.param('page')}\t#{Time.now.to_i}\n"
        file = deleted_file(wiki)
        Util.with_lock(file) { File.binwrite(file, Util.to_euc(line), mode: 'a') }
      end

      def do_action(wiki)
        wiki.set_title('削除されたページ')
        cgi    = wiki.get_cgi
        revert = cgi.submitted?('revert')
        return page_list(wiki) unless revert || cgi.submitted?('forget')

        pages = deleted_pages(wiki).keys & cgi.params('pages')
        revert ? revert(wiki, pages) : forget(wiki, pages)
        wiki.redirect_url(wiki.create_url('action' => 'ADMINDELETED'))
      end

      private

      def deleted_file(wiki)
        "#{wiki.config('log_dir')}/#{DELETED_FILE}"
      end

      # 削除されたページ（同じ名前のページが作り直されたものを除く）を
      # { ページ名 => 削除時刻 } の形で返す
      def deleted_pages(wiki)
        pages = Util.load_config_text(nil, deleted_file(wiki)).split("\n").to_h do |line|
          page, time = line.split("\t")
          [page.to_s, time.to_i]
        end
        pages.reject { |page, _| page.empty? || wiki.page_exists(page) }
      end

      # 削除される直前の内容に戻す
      def revert(wiki, pages)
        pages.each do |page|
          source = wiki.get_backup(page)
          wiki.save_page(page, source) unless source.empty?
        end
      end

      # 記録、バックアップ、添付ファイル、参照権限の設定を削除する
      def forget(wiki, pages)
        file = deleted_file(wiki)
        Util.with_lock(file) do
          rest = deleted_pages(wiki).except(*pages)
          File.binwrite(file, Util.to_euc(rest.map { |page, time| "#{page}\t#{time}\n" }.join))
        end

        dir = wiki.config('backup_dir')
        pages.each do |page|
          Dir.glob("#{Util.url_encode(page)}.*", base: dir) { |name| File.unlink("#{dir}/#{name}") }
          AttachedFiles.delete(wiki, page)
          wiki.set_page_level(page, nil)
        end
      end

      def page_list(wiki)
        rows = deleted_pages(wiki).sort_by { |_, time| -time }.map do |page, time|
          name = Util.escape_html(page)
          url  = wiki.create_url('action' => 'DIFF', 'page' => page)
          <<~HTML
            <tr>
              <td><input type="checkbox" name="pages" value="#{name}"></td>
              <td><a href="#{url}" target="_blank">#{name}</a></td>
              <td>#{Util.format_date(time)}</td>
            </tr>
          HTML
        end
        <<~HTML
          <h2>削除されたページ</h2>
          <form action="#{wiki.create_url}" method="POST">
          <table>
          <tr><th></th><th>ページ名</th><th>削除時刻</th></tr>
          #{rows.join}</table>
          <input type="hidden" name="action" value="ADMINDELETED">
          <input type="submit" name="revert" value="復元">
          <input type="submit" name="forget" value="完全に削除">
          </form>
        HTML
      end
    end
  end
end
