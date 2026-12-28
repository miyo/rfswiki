# frozen_string_literal: true

require_relative 'storage'
require_relative '../../lib/posting'

module Plugin
  module Attach
    # 添付ファイルのアップロード、削除、ダウンロードを行うアクションハンドラ
    class AttachHandler
      # ブラウザの画面に直接表示しても安全な形式。ほかはファイルとして保存させる。
      INLINE_TYPES = %r{\Aimage/(?!svg)}

      # ページごとのファイルのダウンロード回数（{ "ページ名::ファイル名" => 回数 }）
      def self.download_counts(wiki)
        Util.load_config_hash(nil, count_file(wiki))
      end

      def self.count_file(wiki)
        "#{wiki.config('log_dir')}/#{wiki.config('download_count_file')}"
      end

      def do_action(wiki)
        cgi  = wiki.get_cgi
        page = cgi.param('page').to_s
        page = wiki.config('frontpage') if page.empty?
        wiki.set_title('ファイルの添付', true)

        if cgi.submitted?('UPLOAD') then upload(wiki, page)
        elsif cgi.submitted?('DELETE') then delete(wiki, page)
        elsif !cgi.param('CONFIRM').to_s.empty? then confirm(wiki, page)
        else download(wiki, page)
        end
      end

      private

      def file_param(wiki)
        wiki.get_cgi.param('file').to_s
      end

      #=====================================================================
      # アップロード
      #=====================================================================

      def upload(wiki, page)
        return wiki.error(403, '編集は禁止されています。') unless wiki.can_modify_page(page)

        file = upload_name(wiki)
        return wiki.error(400, 'ファイルが指定されていません。') if file.empty?
        return wiki.error(400, 'ページ名に使用できない文字が含まれています。') unless Util.check_pagename(page)

        io = wiki.get_cgi.upload('file')
        return wiki.error(400, 'ファイルが読み込めませんでした。') if io.nil?
        if Storage.exist?(wiki, page, file) && !Storage.can_update?(wiki, page)
          return wiki.error(403, 'ファイルの上書きは許可されていません。')
        end

        begin
          save_file(Storage.path(wiki, page, file), io)
        rescue Errno::ENAMETOOLONG
          return wiki.error(400, 'ファイル名が長すぎます。')
        end
        write_log(wiki, 'UPLOAD', page, file)
        add_reference(wiki, page, file)
        wiki.redirect(page)
      end

      # パスを除いたファイル名。ページに書き込むので、使えない文字は置き換える。
      def upload_name(wiki)
        file_param(wiki).tr('\\', '/').split('/').last.to_s
                        .tr('";', "':").gsub(/[\x00-\x1f]/, ' ').strip
      end

      # 書き込み途中のファイルがダウンロードされないよう、一時ファイルから置き換える
      def save_file(path, io)
        # 一時ファイルは、添付ファイルの名前（ページ名.ファイル名）とは異なる形式にする
        tmp = File.join(File.dirname(path), ".#{Process.pid}.tmp")
        File.open(tmp, 'wb') { |out| IO.copy_stream(io, out) }
        File.rename(tmp, path)
      ensure
        File.unlink(tmp) if tmp && File.exist?(tmp)
      end

      # ページのattachプラグインから添付された場合は、その前にリンクを追加する
      def add_reference(wiki, page, file)
        count = wiki.get_cgi.param('count').to_i
        return unless count.positive? && wiki.page_exists(page)

        name = file.match?(/[,}]/) ? "\"#{file}\"" : file
        Posting.update_page(wiki, page) do |source|
          Posting.replace_plugin_line(source, 'attach', count, arguments: false) do |line|
            "{{ref #{name}}}\n#{line}\n"
          end
        end
      end

      #=====================================================================
      # 削除
      #=====================================================================

      # 削除できない場合のエラー（削除できるならnil）
      def delete_error(wiki, page)
        return wiki.error(403, '編集は禁止されています。') unless wiki.can_modify_page(page)
        unless Storage.can_delete?(wiki, page)
          return wiki.error(403, 'ファイルの削除は許可されていません。')
        end

        wiki.error(400, 'ファイルが指定されていません。') if file_param(wiki).empty?
      end

      def confirm(wiki, page)
        error = delete_error(wiki, page)
        return error if error

        file = Util.escape_html(file_param(wiki))
        <<~HTML
          <a href="#{wiki.create_page_url(page)}">#{Util.escape_html(page)}</a>から#{file}を削除してよろしいですか？
          <form action="#{wiki.create_url}" method="POST">
            <input type="submit" name="DELETE" value="削 除">
            <input type="hidden" name="action" value="ATTACH">
            <input type="hidden" name="page" value="#{Util.escape_html(page)}">
            <input type="hidden" name="file" value="#{file}">
          </form>
        HTML
      end

      def delete(wiki, page)
        error = delete_error(wiki, page)
        return error if error

        file = file_param(wiki)
        if Storage.exist?(wiki, page, file)
          write_log(wiki, 'DELETE', page, file)
          File.unlink(Storage.path(wiki, page, file))
        end
        wiki.redirect(page)
      end

      #=====================================================================
      # ダウンロード
      #=====================================================================

      def download(wiki, page)
        file = file_param(wiki)
        return wiki.error(400, 'ファイルが指定されていません。') if file.empty?
        return wiki.error(404, 'ページが存在しません。') unless wiki.page_exists(page)
        return wiki.error(403, 'ページの参照権限がありません。') unless wiki.can_show(page)
        return wiki.error(404, 'ファイルがみつかりません。') unless Storage.exist?(wiki, page, file)

        type = mime_type(wiki, file)
        $stdout.print "Content-Type: #{type}\n"
        $stdout.print "X-Content-Type-Options: nosniff\n"
        $stdout.print Util.make_content_disposition(file, type.match?(INLINE_TYPES) ? 'inline' : 'attachment')
        IO.copy_stream(Storage.path(wiki, page, file), $stdout)

        write_log(wiki, 'DOWNLOAD', page, file)
        count_up(wiki, page, file)
        exit
      end

      def mime_type(wiki, file)
        types = Util.load_config_hash(wiki, wiki.config('mime_file'))
        type  = types[file.split('.').last.to_s.downcase].to_s
        type.match?(%r{\A[\w.+-]+/[\w.+-]+\z}) ? type : 'application/octet-stream'
      end

      def count_up(wiki, page, file)
        Util.sync_update_config(nil, self.class.count_file(wiki)) do |hash|
          key = "#{page}::#{file}"
          hash.merge(key => hash[key].to_i + 1)
        end
      end

      def write_log(wiki, mode, page, file)
        return if wiki.config('log_dir').to_s.empty? || wiki.config('attach_log_file').to_s.empty?

        client = %w[REMOTE_ADDR HTTP_REFERER HTTP_USER_AGENT].map do |name|
          ENV[name].to_s.empty? ? '-' : ENV[name].b
        end
        line = [mode, Util.url_encode(page), Util.url_encode(file),
                Time.now.strftime('%Y/%m/%d %H:%M:%S'), *client].map(&:b).join(' '.b)
        log  = "#{wiki.config('log_dir')}/#{wiki.config('attach_log_file')}"
        Util.with_lock(log) { File.binwrite(log, "#{line}\n", mode: 'a') }
      end
    end
  end
end
