# frozen_string_literal: true

module Plugin
  module Admin
    # ログファイルとキャッシュファイルを管理するアクションハンドラ
    class AdminLogHandler
      # 対象 => [ファイル名の設定項目, 見出し, 注意書き]
      LOGS = {
        'access'   => ['access_log_file', 'アクセスログ', nil],
        'attach'   => ['attach_log_file', '添付ファイルのログ', nil],
        'download' => ['download_count_file', '添付ファイルダウンロード数のログ',
                       'このログファイルを削除すると添付ファイルのダウンロード数がクリアされます。'],
        'freeze'   => ['freeze_file', 'ページ凍結のログ',
                       'このログファイルを削除すると全てのページ凍結が解除されます。']
      }.freeze

      def do_action(wiki)
        wiki.set_title('ログファイルの管理')
        cgi = wiki.get_cgi
        if    cgi.submitted?('delete')      then with_log(wiki) { |file| delete_log(wiki, file) }
        elsif cgi.submitted?('download')    then with_log(wiki) { |file| download_log(file) }
        elsif cgi.submitted?('deletecache') then delete_cache(wiki)
        else  log_info(wiki)
        end
      end

      private

      # targetパラメータで指定されたログファイルのパスをブロックに渡す
      def with_log(wiki)
        target = wiki.get_cgi.param('target')
        return wiki.error(400, 'パラメータが不正です。') unless LOGS.key?(target)

        file = log_file(wiki, target)
        return wiki.error(404, 'ログファイルはありません。') if file.nil?

        yield file
      end

      # ログファイルのパス（存在しなければnil）
      def log_file(wiki, target)
        file = "#{wiki.config('log_dir')}/#{wiki.config(LOGS[target].first)}"
        file if File.file?(file)
      end

      def cache_files(wiki)
        Dir.glob("#{wiki.config('log_dir')}/*.cache").sort
      end

      def reload(wiki)
        wiki.redirect_url(wiki.create_url('action' => 'ADMINLOG'))
      end

      def delete_log(wiki, file)
        Util.with_lock(file) { File.unlink(file) }
        reload(wiki)
      end

      def delete_cache(wiki)
        cache_files(wiki).each { |file| File.unlink(file) }
        reload(wiki)
      end

      def download_log(file)
        $stdout.print "Content-Type: text/plain\nX-Content-Type-Options: nosniff\n"
        $stdout.print Util.make_content_disposition(File.basename(file), 'attachment')
        IO.copy_stream(file, $stdout)
        exit
      end

      #=====================================================================
      # 画面
      #=====================================================================

      def log_info(wiki)
        LOGS.map { |target, (_, title, note)| log_form(wiki, target, title, note) }.join + cache_form(wiki)
      end

      def log_form(wiki, target, title, note)
        note = "<p>※#{note}</p>\n" if note
        file = log_file(wiki, target)
        return "<h2>#{title}</h2>\n<p>ログファイルはありません。</p>\n#{note}" if file.nil?

        <<~HTML
          <h2>#{title}</h2>
          <p>#{file_label(file)}</p>
          <form action="#{wiki.create_url}" method="POST">
            <input type="submit" name="download" value="ダウンロード">
            <input type="submit" name="delete" value="ファイル削除">
            <input type="hidden" name="target" value="#{target}">
            <input type="hidden" name="action" value="ADMINLOG">
          </form>
          #{note}
        HTML
      end

      def cache_form(wiki)
        title = '<h2>キャッシュファイル</h2>'
        files = cache_files(wiki)
        return "#{title}\n<p>キャッシュファイルはありません。</p>\n" if files.empty?

        <<~HTML
          #{title}
          <ul>
          #{files.map { |file| "<li>#{file_label(file)}</li>\n" }.join}</ul>
          <form action="#{wiki.create_url}" method="POST">
            <input type="submit" name="deletecache" value="キャッシュを削除">
            <input type="hidden" name="action" value="ADMINLOG">
          </form>
        HTML
      end

      # ファイル名とサイズ（KB単位で切り上げ）
      def file_label(file)
        "#{Util.escape_html(File.basename(file))}(#{(File.size(file) / 1024.0).ceil}KB)"
      end
    end
  end
end
