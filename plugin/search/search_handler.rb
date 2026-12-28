# frozen_string_literal: true

module Plugin
  module Search
    # 検索を実行して結果を表示するアクションハンドラ
    class SearchHandler
      def do_action(wiki)
        cgi          = wiki.get_cgi
        word         = Util.trim(cgi.param('word'))
        or_search    = cgi.param('t') == 'or'
        with_content = cgi.param('c') == 'true'

        wiki.set_title('検索')
        form(wiki, word, or_search, with_content) + search(wiki, word, or_search, with_content)
      end

      private

      def form(wiki, word, or_search, with_content)
        checked = ->(flag) { ' checked' if flag }
        "<form method=\"GET\" action=\"#{wiki.create_url}\">\n" \
          "キーワード <input type=\"text\" name=\"word\" size=\"20\" value=\"#{Util.escape_html(word)}\"> " \
          "<input type=\"radio\" name=\"t\" id=\"and\" value=\"and\"#{checked.(!or_search)}>" \
          "<label for=\"and\">AND</label>\n" \
          "<input type=\"radio\" name=\"t\" id=\"or\" value=\"or\"#{checked.(or_search)}>" \
          "<label for=\"or\">OR</label>\n" \
          "<input type=\"checkbox\" id=\"contents\" name=\"c\" value=\"true\"#{checked.(with_content)}>" \
          "<label for=\"contents\">ページ内容も含める</label>\n" \
          '<input type="submit" value=" 検 索 "><input type="hidden" name="action" value="SEARCH">' \
          "</form>\n"
      end

      # 半角の英字は大文字と小文字を区別しない
      def search(wiki, word, or_search, with_content)
        words = word.upcase(:ascii).split(/[ 　]+/).reject(&:empty?)
        return '' if words.empty?

        items = wiki.get_page_list(permit: 'show').filter_map do |page|
          text  = with_content ? "#{page}\n#{wiki.get_page(page)}" : page
          index = find(text.upcase(:ascii), words, or_search)
          next if index.nil?

          "<li><a href=\"#{wiki.create_page_url(page)}\">#{Util.escape_html(page)}</a>" \
            " - #{Util.escape_html(line_at(text, index))}</li>\n"
        end
        items.empty? ? '' : "<ul>\n#{items.join}</ul>\n"
      end

      # 一致した位置。OR検索では最初に見つかった語、AND検索では最後の語の位置を返す。
      def find(text, words, or_search)
        return words.lazy.filter_map { |word| text.index(word) }.first if or_search

        indexes = words.map { |word| text.index(word) || (return nil) }
        indexes.last
      end

      # index番目の文字を含む行
      def line_at(text, index)
        first = index.zero? ? 0 : (text.rindex("\n", index - 1) || -1) + 1
        text[first...(text.index("\n", index) || text.length)]
      end
    end
  end
end
