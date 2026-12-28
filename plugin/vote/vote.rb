# frozen_string_literal: true

module Plugin
  module Vote
    # 簡易的な投票フォームと途中経過を表示します。
    #
    #   {{vote 投票名,項目1,項目2}}
    #
    # 例えば以下のように使用します。
    # 第一引数にはその投票を示すわかりやすい名前をつけてください。
    # 第二引数以降が実際に表示される選択項目になります。
    #
    #   {{vote FSWikiの感想,よい,普通,ダメ}}
    class Vote
      # 投票の結果（{ 項目 => 得票数 }）を保存するファイル
      def self.file(wiki, name)
        Util.make_filename(wiki.config('log_dir'), Util.url_encode(name), 'vote')
      end

      def paragraph(wiki, name = nil, *items)
        return Util.paragraph_error('投票名が指定されていません。') if name.to_s.empty?
        return Util.paragraph_error('項目名が指定されていません。') if items.empty?

        counts = Util.load_config_hash(nil, self.class.file(wiki, name))
        parser = Wiki::HTMLParser.new(wiki)
        rows   = items.map do |item|
          "<tr>\n<td>#{parser.parse_line(item).join}</td>\n" \
            "<td>#{counts[item].to_i}票 #{button(wiki, name, item)}</td>\n</tr>\n"
        end
        "<table>\n<tr>\n<th>項目</th>\n<th>得票数</th>\n</tr>\n#{rows.join}</table>\n"
      end

      private

      # 検索エンジンの巡回などで投票されないよう、リンクではなくボタンにする
      def button(wiki, name, item)
        fields = { 'action' => 'VOTE', 'page' => wiki.get_cgi.param('page'), 'vote' => name, 'item' => item }
        inputs = fields.map do |key, value|
          "<input type=\"hidden\" name=\"#{key}\" value=\"#{Util.escape_html(value)}\">"
        end
        "<form method=\"post\" action=\"#{wiki.create_url}\" style=\"display: inline\">" \
          "#{inputs.join}<input type=\"submit\" value=\"投票\"></form>"
      end
    end
  end
end
