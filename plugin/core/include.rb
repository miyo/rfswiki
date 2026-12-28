# frozen_string_literal: true

module Plugin
  module Core
    # 指定したページ、またはその中の指定したパラグラフを取り込むパラグラフプラグイン
    #
    #   {{include ページ名}}
    #   {{include ページ名,パラグラフ名}}
    class Include
      MAX_COUNT = 50

      def initialize
        @count = 0
        @stack = [] # 取り込み中のページ（無限ループの防止用）
      end

      def paragraph(wiki, page, name = nil)
        cgi  = wiki.get_cgi
        page = page.to_s
        @count += 1

        return failure('includeプラグインが多すぎます。') if @count > MAX_COUNT
        return failure('ページが指定されていません。') if page.empty?
        return failure('ページが存在しません。') unless wiki.page_exists(page)
        return failure('ページの参照権限がありません。') unless wiki.can_show(page)
        if page == cgi.param('page') || @stack.include?(page)
          return failure('同一のページはincludeできません。')
        end

        source = wiki.get_page(page)
        name   = Util.trim(name)
        unless name.empty?
          source = extract(source, name)
          return failure('ページが存在しません。') if source.nil?
          return failure('パラグラフの本文が存在しません。') if source.empty?
        end

        parse(wiki, page, source)
        nil
      end

      private

      def failure(message)
        Util.paragraph_error(message, 'WIKI')
      end

      # 見出しの次の行から、同じレベル以上の見出しの前までを取り出す。
      # 見出しがなければnil、本文がなければ空文字列を返す。
      def extract(source, name)
        heading = Regexp.escape(name)
        %w[!!! !! !].each do |mark|
          return '' if source.match?(/(?:\n|\A)#{mark}\s*#{heading}\s*(?:\n#{mark}|\Z)/)

          match = /(?:\n|\A)#{mark}\s*#{heading}\s*\n(.*?)\s*(?:\n#{mark}|\Z)/m.match(source)
          return match[1] if match
        end
        nil
      end

      # 取り込んだ内容の中では、取り込み元のページを表示中のページとして扱う
      def parse(wiki, page, source)
        cgi     = wiki.get_cgi
        current = cgi.param('page')
        @stack.push(page)
        cgi.set_param('page', page)
        wiki.get_current_parser.parse(source)
      ensure
        cgi.set_param('page', current)
        @stack.pop
      end
    end
  end
end
