# frozen_string_literal: true

module Plugin
  module Core
    # 編集に使用する文法に応じたヘルプのページを表示するパラグラフプラグイン
    #
    #   {{format_help}}
    class FormatHelp
      def paragraph(wiki)
        cgi  = wiki.get_cgi
        page = "Help/#{wiki.get_edit_format}"

        # 子Wikiの場合は、ルートのWikiのヘルプを表示する
        path   = (['..'] * cgi.path_info.count('/')).join('/')
        source = wiki.storage.get_page(page, path)
        return Util.paragraph_error('ページが存在しません。', 'WIKI') if source.empty?

        current = cgi.param('page')
        cgi.set_param('page', page)
        begin
          wiki.get_current_parser.parse(source)
        ensure
          cgi.set_param('page', current)
        end
        nil
      end
    end
  end
end
