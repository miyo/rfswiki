# frozen_string_literal: true

module Plugin
  module Search
    # 検索フォームを表示します。
    #
    #   {{search}}
    #
    # サイドバーに表示する場合はvオプションをつけてください。
    #
    #   {{search v}}
    class SearchForm
      def paragraph(wiki, way = nil)
        br = '<br>' if way.to_s.casecmp?('v')
        "<form method=\"GET\" action=\"#{wiki.create_url}\">\n" \
          "キーワード <input type=\"TEXT\" name=\"word\" size=\"20\">#{br}" \
          '<input type="RADIO" name="t" value="and" id="and" checked><label for="and">AND</label> ' \
          "<input type=\"RADIO\" name=\"t\" value=\"or\" id=\"or\"><label for=\"or\">OR</label> #{br}" \
          '<input type="checkbox" id="contents" name="c" value="true">' \
          "<label for=\"contents\">ページ内容も含める</label>\n" \
          '<input type="SUBMIT" value=" 検 索 ">' \
          '<input type="HIDDEN" name="action" value="SEARCH">' \
          "</form>\n"
      end
    end
  end
end
