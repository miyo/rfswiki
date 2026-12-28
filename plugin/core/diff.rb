# frozen_string_literal: true

module Plugin
  module Core
    # 差分と変更履歴を表示し、以前の内容に戻すアクションハンドラ
    class Diff
      def do_action(wiki)
        cgi  = wiki.get_cgi
        page = cgi.param('page').to_s
        page = wiki.config('frontpage') if page.empty?
        return wiki.error(403, '参照権限がありません。') unless wiki.can_show(page)

        generation = cgi.param('generation').to_s
        return rollback(wiki, page, cgi.param('rollback')) if cgi.submitted?('rollback')
        return show_diff(wiki, page, '', '0') unless wiki.storage.backup_type == 'all'

        if cgi.submitted?('clear') && admin?(wiki)
          wiki.storage.delete_backup_files(page)
          show_history(wiki, page)
        elsif !generation.empty?
          show_diff(wiki, page, '', generation)
        elsif !cgi.param('diff').to_s.empty?
          show_diff(wiki, page, cgi.param('from').to_s, cgi.param('to').to_s)
        else
          show_history(wiki, page)
        end
      end

      # ページの表示時に「差分」または「履歴」メニューを有効にするフック
      def hook(wiki, _name)
        label = wiki.storage.backup_type == 'all' ? '履歴' : '差分'
        wiki.add_menu(label, wiki.create_url('action' => 'DIFF', 'page' => wiki.get_cgi.param('page')))
      end

      # 差分をブラウザ上で表示するHTML（jsdifflibを使用）
      def self.diff_html(wiki, new_text, old_text)
        uri = "#{wiki.config('theme_uri')}/resources/jsdifflib"
        <<~HTML
          <script type="text/javascript" src="#{uri}/difflib.js"></script>
          <script type="text/javascript" src="#{uri}/diffview.js"></script>
          <link href="#{uri}/diffview.css" type="text/css" rel="stylesheet" />
          <script type="text/javascript">
          function diffUsingJS(type) {
            var base    = difflib.stringAsLines(document.getElementById("baseText").value);
            var newtxt  = difflib.stringAsLines(document.getElementById("newText").value);
            var opcodes = new difflib.SequenceMatcher(base, newtxt).get_opcodes();
            var output  = document.getElementById("diffoutputdiv");
            while (output.firstChild) output.removeChild(output.firstChild);
            output.appendChild(diffview.buildView({
              baseTextLines: base,
              newTextLines: newtxt,
              opcodes: opcodes,
              baseTextName: "Base Text",
              newTextName: "New Text",
              contextSize: null,
              viewType: type // 0: サイドバイサイド、1: インライン
            }));
          }
          </script>
          <input id="newText"  type="hidden" value="#{Util.escape_html(new_text)}">
          <input id="baseText" type="hidden" value="#{Util.escape_html(old_text)}">
          <input type="checkbox" id="viewtype" onclick="diffUsingJS(this.checked ? 0 : 1)"><label for="viewtype">サイドバイサイドで表示</label>
          <div id="diffoutputdiv"></div>
          <script type="text/javascript">
            diffUsingJS(1);
          </script>
        HTML
      end

      # 最後の更新の差分の文字列（削除された行は-、追加された行は+で始まる）
      def self.diff_text(wiki, page)
        format = wiki.get_edit_format
        old = wiki.convert_from_fswiki(wiki.get_backup(page), format).split("\n")
        new = wiki.convert_from_fswiki(wiki.get_page(page), format).split("\n")

        result = +''
        i = j = 0
        [*common_lines(old, new), [old.size, new.size]].each do |x, y|
          old[i...x].each { |line| result << "-#{line}\n" }
          new[j...y].each { |line| result << "+#{line}\n" }
          i = x + 1
          j = y + 1
        end
        result
      end

      # 最長共通部分列を [oldの位置, newの位置] の配列で返す（Hunt-Szymanski法）
      def self.common_lines(old, new)
        positions = new.each_index.group_by { |index| new[index] }
        tails     = [] # tails[n]: 長さn+1の共通部分列のうち、末尾の位置が最小のもの
        old.each_with_index do |line, x|
          (positions[line] || []).reverse_each do |y|
            length = tails.bsearch_index { |tail| tail[1] >= y } || tails.size
            tails[length] = [x, y, length.zero? ? nil : tails[length - 1]]
          end
        end

        result = []
        node   = tails.last
        while node
          result.unshift(node.first(2))
          node = node[2]
        end
        result
      end
      private_class_method :common_lines

      private

      def admin?(wiki)
        login = wiki.get_login_info
        !login.nil? && login['type'].to_i.zero?
      end

      # 以前の内容に戻す
      def rollback(wiki, page, generation)
        return wiki.error(403, '更新権限がありません。') unless wiki.can_modify_page(page)

        # 空の内容を保存するとページが削除されてしまうので、確認しておく
        source = wiki.get_backup(page, generation)
        return wiki.error(404, '指定されたバージョンは存在しません。') if source.empty?

        wiki.save_page(page, source)
        wiki.redirect(page)
      end

      def show_diff(wiki, page, from, to)
        wiki.set_title("#{page}の変更点")
        format   = wiki.get_edit_format
        new, old = [from, to].map do |generation|
          text = generation.empty? ? wiki.get_page(page) : wiki.get_backup(page, generation)
          wiki.convert_from_fswiki(text, format)
        end
        html = Diff.diff_html(wiki, new, old)

        # 2つのバージョンを選んで比較した場合は、戻すボタンを表示しない
        if wiki.get_cgi.param('diff').to_s.empty? && wiki.can_modify_page(page)
          html += <<~HTML
            <form action="#{wiki.create_url}" method="POST">
              <input type="submit" value="このバージョンに戻す"/>
              <input type="hidden" name="action" value="DIFF"/>
              <input type="hidden" name="page" value="#{Util.escape_html(page)}"/>
              <input type="hidden" name="rollback" value="#{Util.escape_html(to)}"/>
            </form>
          HTML
        end
        html
      end

      # 変更履歴の一覧（世代バックアップを行っている場合）
      def show_history(wiki, page)
        wiki.set_title("#{page}の変更履歴")
        times = wiki.storage.get_backup_list(page)
        return '履歴はありません。' if times.empty?

        editors = load_editors(wiki, page)
        items = times.each_with_index.map do |time, index|
          history_item(wiki, page, time, times.size - 1 - index, index.zero?, editors)
        end
        clear = "<input type=\"submit\" name=\"clear\" formmethod=\"post\" value=\"履歴をすべて削除\">\n" if admin?(wiki)
        <<~HTML
          <form><ul>
          #{items.join("\n")}
          </ul><input type="hidden" name="page" value="#{Util.escape_html(page)}">
          <input type="hidden" name="action" value="DIFF">
          <input type="submit" name="diff" value="選択したリビジョン間の差分を表示">
          #{clear}</form>
        HTML
      end

      def history_item(wiki, page, time, generation, checked, editors)
        radios = %w[from to].map do |name|
          "<input type=\"radio\" name=\"#{name}\" value=\"#{generation}\"#{' checked' if checked}>"
        end
        params = { 'page' => page, 'generation' => generation }
        # 編集ログの時刻は1秒ずれることがある
        editor = editors[time] || editors[time - 1] || editors[time + 1]
        "<li>#{radios.join}" \
          "<a href=\"#{wiki.create_url({ 'action' => 'DIFF' }.merge(params))}\">#{Util.format_date(time)}</a> " \
          "<a href=\"#{wiki.create_url({ 'action' => 'SOURCE' }.merge(params))}\">ソース</a>" \
          "#{" by #{Util.escape_html(editor)}" if editor}</li>"
      end

      # editlogプラグインのログから、編集者を { 時刻 => ユーザID } の形で取得する
      def load_editors(wiki, page)
        file = "#{wiki.config('log_dir')}/useredit.log"
        return {} unless File.exist?(file)

        Util.from_euc(File.binread(file)).each_line.with_object({}) do |line, editors|
          _date, _time, unixtime, _action, subject, id = line.split
          editors[unixtime.to_i] = id || 'anonymous' if subject && Util.url_decode(subject) == page
        end
      end
    end
  end
end
