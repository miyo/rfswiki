# frozen_string_literal: true

require_relative 'attached_files'

module Plugin
  module Admin
    # ページの凍結、削除、参照権限の設定をまとめて行うアクションハンドラ
    class AdminPageHandler
      FILTER_FILE  = 'filter.dat' # 最後に使用したフィルタ（「種類:文字列」の形式）
      FILTER_TYPES = %w[AND OR NOT].freeze
      LEVELS       = %w[公開 ユーザ 管理者].freeze

      # ボタンの名前 => 選択されたページごとの処理
      OPERATIONS = {
        'freeze'       => ->(wiki, page) { wiki.freeze_page(page) },
        'unfreeze'     => ->(wiki, page) { wiki.un_freeze_page(page) },
        'delete'       => ->(wiki, page) { wiki.save_page(page, '') },
        'delete_files' => lambda do |wiki, page|
          wiki.save_page(page, '')
          AttachedFiles.delete(wiki, page)
        end,
        'show_all'     => ->(wiki, page) { wiki.set_page_level(page, 0) },
        'show_user'    => ->(wiki, page) { wiki.set_page_level(page, 1) },
        'show_admin'   => ->(wiki, page) { wiki.set_page_level(page, 2) }
      }.freeze

      def do_action(wiki)
        wiki.set_title('ページの管理')
        _, operation = OPERATIONS.find { |name, _| wiki.get_cgi.submitted?(name) }
        return page_list(wiki) if operation.nil?

        pages = wiki.get_page_list & wiki.get_cgi.params('pages')
        pages.each { |page| operation.call(wiki, page) }
        wiki.redirect_url(wiki.create_url('action' => 'ADMINPAGE'))
      end

      private

      def page_list(wiki)
        type, filter = load_filter(wiki)
        frozen = wiki.get_freeze_list
        rows   = wiki.get_page_list.select { |page| match?(page, type, filter.split) }
                     .map { |page| page_row(wiki, page, frozen.include?(page)) }
        types  = FILTER_TYPES.map do |name|
          "<input type=\"radio\" name=\"filterType\" value=\"#{name}\"#{' checked' if name == type}>#{name}"
        end
        <<~HTML
          <h2>ページ一覧</h2>
          <form action="#{wiki.create_url}" method="POST">
            <p>
              フィルタ
              <input type="text" name="filter" size="30" value="#{Util.escape_html(filter)}">
              #{types.join("\n    ")}
              <input type="submit" value="再表示">
            </p>
            <table>
            <tr>
              <th><br></th>
              <th>状態</th>
              <th>参照</th>
              <th width="200">ページ名</th>
              <th>最終更新日時</th>
            </tr>
          #{rows.join}  </table>
            <br>
            <input type="hidden" name="action" value="ADMINPAGE">
            <h3>ページの凍結</h3>
            <p>チェックしたページを凍結します。凍結したページは管理者のみ編集可能となります。</p>
            <input type="submit" name="freeze" value=" 凍 結 ">
            <input type="submit" name="unfreeze" value="凍結解除">
            <h3>ページの削除</h3>
            <p>チェックしたページを削除します。</p>
            <input type="submit" name="delete" value=" 削 除 ">
            <input type="submit" name="delete_files" value="添付ファイルも削除">
            <h3>参照権限の設定</h3>
            <p>チェックしたページの参照権限を設定します。</p>
            <input type="submit" name="show_all" value=" 公 開 ">
            <input type="submit" name="show_user" value="ユーザのみ">
            <input type="submit" name="show_admin" value="管理者のみ">
          </form>
        HTML
      end

      def page_row(wiki, page, frozen)
        name = Util.escape_html(page)
        <<~HTML
          <tr>
            <td><input type="checkbox" name="pages" value="#{name}"></td>
            <td align="center">#{frozen ? '凍結' : '<br>'}</td>
            <td>#{LEVELS[wiki.get_page_level(page)]}</td>
            <td><a href="#{wiki.create_page_url(page)}">#{name}</a></td>
            <td>#{Util.format_date(wiki.get_last_modified(page))}</td>
          </tr>
        HTML
      end

      # フィルタの [種類, 文字列]。指定されていれば保存し、なければ前回のものを使う。
      def load_filter(wiki)
        filter = wiki.get_cgi.param('filter')
        if filter
          type = wiki.get_cgi.param('filterType')
          type = 'AND' unless FILTER_TYPES.include?(type)
          Util.save_config_text(wiki, FILTER_FILE, "#{type}:#{filter}")
          return [type, filter]
        end

        type, filter = Util.load_config_text(wiki, FILTER_FILE).split(':', 2)
        FILTER_TYPES.include?(type) ? [type, filter.to_s] : ['AND', '']
      end

      def match?(page, type, words)
        case type
        when 'OR'  then words.empty? || words.any? { |word| page.include?(word) }
        when 'NOT' then words.none? { |word| page.include?(word) }
        else words.all? { |word| page.include?(word) }
        end
      end
    end
  end
end
