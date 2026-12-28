# frozen_string_literal: true

require_relative '../../lib/posting'

module Plugin
  module Comment
    # １行コメントを書き込むためのフォームを出力します。
    #
    #   {{comment}}
    #
    # 通常、コメントは投稿フォームの上に追加されていきますが、
    # オプションでフォームの下に新着順表示するようにできます。
    #
    #   {{comment reverse}}
    #
    # tailオプションをつけるとページの最後にコメントを追加します。
    # フッタなどにcommentプラグインを配置して全ページにコメントを
    # つけたい場合に有効です。
    #
    #   {{comment tail}}
    class Comment
      def initialize
        @counts = Hash.new(0) # ページごとの、これまでに表示したフォームの数
      end

      def paragraph(wiki, option = nil)
        page = wiki.get_cgi.param('page').to_s
        @counts[page] += 1

        template = HTMLTemplate.new("#{wiki.config('tmpl_dir')}/comment.tmpl")
        template.param('NAME' => Posting.default_name(wiki))
        "<form method=\"post\" action=\"#{wiki.create_url}\">\n#{template.output}" \
          "<input type=\"hidden\" name=\"action\" value=\"COMMENT\">\n" \
          "<input type=\"hidden\" name=\"page\" value=\"#{Util.escape_html(page)}\">\n" \
          "<input type=\"hidden\" name=\"count\" value=\"#{@counts[page]}\">\n" \
          "<input type=\"hidden\" name=\"option\" value=\"#{Util.escape_html(option)}\">\n" \
          "</form>\n"
      end
    end
  end
end
