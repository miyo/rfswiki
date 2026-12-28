# frozen_string_literal: true

module Plugin
  module Attach
    # MIMEタイプの設定を行うアクションハンドラ
    class AdminMIMEHandler
      def do_action(wiki)
        wiki.set_title('MIMEタイプの設定')
        if wiki.get_cgi.submitted?('ADD') then add(wiki)
        elsif wiki.get_cgi.submitted?('DELETE') then delete(wiki)
        else form(wiki)
        end
      end

      private

      def form(wiki)
        types = Util.load_config_hash(wiki, wiki.config('mime_file'))
        rows  = types.sort.map do |ext, type|
          "<tr>\n" \
            "  <td><input type=\"checkbox\" name=\"extention\" value=\"#{Util.escape_html(ext)}\"></td>\n" \
            "  <td>#{Util.escape_html(ext)}</td>\n" \
            "  <td>#{Util.escape_html(type)}</td>\n" \
            "</tr>\n"
        end
        <<~HTML
          <h2>MIMEタイプの登録</h2>
          <form action="#{wiki.create_url}" method="POST">
            拡張子（ドットは不要） <input type="text" name="extention" size="5">
            MIMEタイプ <input type="text" name="mimetype" size="20">
            <input type="submit" name="ADD" value="登録">
            <input type="hidden" name="action" value="ADMINMIME">
          </form>
          <h2>登録済のMIMEタイプ</h2>
          <form action="#{wiki.create_url}" method="POST">
          <table>
          <tr><th>&nbsp;</th><th>拡張子</th><th>MIMEタイプ</th></tr>
          #{rows.join}</table>
          <input type="submit" name="DELETE" value="選択項目を削除">
          <input type="hidden" name="action" value="ADMINMIME">
          </form>
        HTML
      end

      def add(wiki)
        ext  = Util.trim(wiki.get_cgi.param('extention')).delete_prefix('.').downcase
        type = Util.trim(wiki.get_cgi.param('mimetype'))
        return wiki.error(400, '拡張子とMIMEタイプを入力してください。') if ext.empty? || type.empty?
        unless type.match?(%r{\A[\w.+-]+/[\w.+-]+\z})
          return wiki.error(400, 'MIMEタイプの形式が不正です。')
        end

        update(wiki) { |types| types.merge(ext => type) }
      end

      def delete(wiki)
        selected = wiki.get_cgi.params('extention')
        update(wiki) { |types| types.reject { |ext, _| selected.include?(ext) } }
      end

      def update(wiki, &block)
        Util.sync_update_config(wiki, wiki.config('mime_file'), &block)
        wiki.redirect_url(wiki.create_url('action' => 'ADMINMIME'))
      end
    end
  end
end
