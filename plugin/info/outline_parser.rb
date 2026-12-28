# frozen_string_literal: true

require_relative '../../lib/wiki/html_parser'

module Plugin
  module Info
    # 見出しだけを抽出し、入れ子のリストに変換するパーサ
    class OutlineParser < Wiki::HTMLParser
      # url: 見出しへのリンクの「#」より前の部分
      def initialize(wiki, url)
        super(wiki)
        @url     = url
        @outline = +''
        @opened  = [] # 開いているリストごとの、<li>が閉じられていないかどうか
        @number  = 0
      end

      def outline(source)
        parse(source)
        close_level until @opened.empty?
        @outline
      end

      def l_headline(level, contents)
        close_level while @opened.size > level
        close_item if @opened.size == level
        while @opened.size < level
          close_item
          @outline << "<ul class=\"outline\">\n"
          @opened << false
        end
        @outline << "<li><a href=\"#{@url}#p#{@number}\">#{Util.delete_tag(contents.join)}</a>"
        @opened[-1] = true
        @number += 1
      end

      # インラインプラグインは実行しない
      def plugin(_plugin); end

      # 見出しを出力する可能性があるWIKI形式のプラグインだけを実行する。
      # outline自身を実行すると無限ループになる。
      def l_plugin(plugin)
        return if plugin.command == 'outline'

        super if @wiki.get_plugin_info(plugin.command)&.fetch('format') == 'WIKI'
      end

      private

      def close_item
        @outline << "</li>\n" if @opened.last
        @opened[-1] = false unless @opened.empty?
      end

      def close_level
        close_item
        @outline << "</ul>\n"
        @opened.pop
      end
    end
  end
end
