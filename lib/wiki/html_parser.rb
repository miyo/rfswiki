# frozen_string_literal: true

require_relative 'parser'

class Wiki
  ##############################################################################
  #
  # WikiフォーマットをHTMLに変換するパーサ（Wiki::HTMLParserからの移植）
  #
  ##############################################################################
  class HTMLParser < Parser
    URL_ESCAPES = { '"' => '&quot;', '<' => '&lt;', '>' => '&gt;' }.freeze

    # 変換結果
    attr_reader :html

    # trueにすると、見出しにパート編集のリンクを付けない
    attr_accessor :no_partedit

    # main: ページの本文ならtrue（見出しにアンカーと編集リンクを付ける）
    def initialize(wiki, main = false)
      super(wiki)
      @main = main
      @html = +''

      @pre       = +''
      @quote     = +''
      @paragraph = false
      @table     = false

      @level      = 0     # リストの深さ
      @numbered   = false # 直前のリストが番号付きかどうか
      @close_tags = []    # 開いているリストの終了タグ
      @open_items = {}    # 終了タグを出力していない<li>がある深さ

      @headline_count = 0
      @partedit_count = Hash.new(-1)
    end

    def end_parse
      end_blocks
      end_paragraph
    end

    #===========================================================================
    # 行の書式
    #===========================================================================

    def l_list(level, contents)
      end_paragraph
      end_list if @numbered && level <= @level
      @numbered = false
      add_list_item('ul', level, contents)
    end

    def l_numlist(level, contents)
      end_paragraph
      end_list if !@numbered && level >= @level
      @numbered = true
      add_list_item('ol', level, contents)
    end

    def l_headline(level, contents)
      end_paragraph
      end_blocks

      tag     = "h#{level + 1}"
      content = contents.join
      if @main
        content = "<span class=\"sanchor\">&nbsp;</span>#{content}" if level == 2
        @html << "<#{tag}><a name=\"p#{@headline_count}\">#{content}</a></#{tag}>\n"
        add_part_links unless no_partedit
      else
        @html << "<#{tag}>#{content}</#{tag}>\n"
      end
      @headline_count += 1
    end

    def l_line
      end_paragraph
      end_blocks
      @html << "<hr>\n"
    end

    # 段落の区切り
    def l_paragraph
      end_blocks
      if @paragraph
        end_paragraph
      elsif br_mode?
        @html << "<br>\n"
      end
    end

    # 整形済みテキスト
    def l_verbatim(line)
      end_paragraph
      end_list
      end_table
      end_quote
      @pre << Util.escape_html(line.sub(/\A\s/, '')) << "\n"
    end

    def l_table(row)
      end_list
      end_verbatim
      end_quote

      tag = @table ? 'td' : 'th'
      @html << "<table>\n" unless @table
      @table = true

      # 内容が「<<」のセルは左のセルと結合する
      cells = row.map(&:join).each_with_object([]) do |html, result|
        if html == '&lt;&lt;' && !result.empty?
          result.last[:colspan] += 1
        else
          result << { colspan: 1, html: html }
        end
      end
      @html << "<tr>\n"
      cells.each { |cell| @html << "<#{tag} colspan=\"#{cell[:colspan]}\">#{cell[:html]}</#{tag}>\n" }
      @html << "</tr>\n"
    end

    # どの書式にも該当しない行
    def l_text(contents)
      end_blocks
      @html << '<p>' unless @paragraph
      @paragraph = true
      @html << contents.join
      @html << "<br>\n" if br_mode?
    end

    def l_quotation(contents)
      end_list
      end_verbatim
      end_table
      @quote << "<p>#{contents.join}</p>\n"
    end

    def l_explanation(term, description)
      end_blocks
      @html << "<dl>\n<dt>#{term.join}</dt>\n<dd>#{description.join}</dd>\n</dl>\n"
    end

    # パラグラフプラグインとブロックプラグイン
    def l_plugin(plugin)
      end_paragraph
      end_blocks
      @html << @wiki.process_plugin(plugin, self).to_s
    end

    def l_image(page, file, width = nil, height = nil)
      end_paragraph
      end_blocks
      url  = @wiki.create_url('action' => 'ATTACH', 'page' => page, 'file' => file)
      size = +''
      size << " width=\"#{Util.escape_html(width)}\""   unless width.to_s.empty?
      size << " height=\"#{Util.escape_html(height)}\"" unless height.to_s.empty?
      @html << "<div class=\"image\"><img src=\"#{url}\"#{size}/></div>\n"
    end

    #===========================================================================
    # 行の中の書式
    #===========================================================================

    def text(text)
      Util.escape_html(text)
    end

    def bold(text)
      "<strong>#{parse_line(text).join}</strong>"
    end

    def italic(text)
      "<em>#{parse_line(text).join}</em>"
    end

    def underline(text)
      "<ins>#{parse_line(text).join}</ins>"
    end

    def denialline(text)
      "<del>#{parse_line(text).join}</del>"
    end

    def error(message)
      "<span class=\"error\">#{Util.escape_html(message)}</span>"
    end

    def plugin(plugin)
      @wiki.process_plugin(plugin, self)
    end

    def url_anchor(url, name = nil)
      name = url if name.to_s.empty?
      href = url.gsub(/["<>]/, URL_ESCAPES)

      if url == name && url.match?(/\.(gif|jpg|jpeg|bmp|png)\z/i) && enabled?('display_image')
        "<img src=\"#{href}\">"
      else
        target = ' target="_blank"' if new_window?(url)
        "<a href=\"#{href}\"#{target}>#{Util.escape_html(name)}</a>"
      end
    end

    def wiki_anchor(page, name = nil)
      name  = page if name.to_s.empty?
      label = Util.escape_html(name)
      return page_anchor(@wiki.create_page_url(page), label) if @wiki.page_exists(page)

      # 最後の「#」以降をアンカーとみなす
      if (match = /\A(.*)#([^#]+)\z/m.match(page))
        anchor = "##{Util.escape_html(match[2])}"
        return page_anchor(anchor, label) if match[1].empty?
        return page_anchor(@wiki.create_page_url(match[1]) + anchor, label) if @wiki.page_exists(match[1])
      end

      # 新規ページ作成用のリンク
      "<span class=\"nopage\">#{label}</span><a href=\"#{@wiki.create_page_url(page)}\">?</a>"
    end

    private

    def enabled?(name)
      @wiki.config(name).to_i == 1
    end

    def br_mode?
      enabled?('br_mode')
    end

    def new_window?(url)
      enabled?('open_new_window') && (!enabled?('inside_same_window') || url.index('://').to_i.positive?)
    end

    def page_anchor(url, label)
      "<a href=\"#{url}\" class=\"wikipage\">#{label}</a>"
    end

    #===========================================================================
    # 開いている要素を閉じる
    #===========================================================================

    def end_blocks
      end_list
      end_verbatim
      end_table
      end_quote
    end

    def end_paragraph
      @html << "</p>\n" if @paragraph
      @paragraph = false
    end

    def end_list
      until @level.zero?
        close_list_item
        close_list
      end
    end

    def end_verbatim
      @html << "<pre>#{@pre}</pre>\n" unless @pre.empty?
      @pre = +''
    end

    def end_table
      @html << "</table>\n" if @table
      @table = false
    end

    def end_quote
      @html << "<blockquote>#{@quote}</blockquote>\n" unless @quote.empty?
      @quote = +''
    end

    #===========================================================================
    # リスト
    #===========================================================================

    def add_list_item(tag, level, contents)
      end_verbatim
      end_table
      end_quote

      if level > @level
        while @level < level
          @html << "<#{tag}>\n"
          @close_tags.push("</#{tag}>\n")
          @level += 1
        end
      else
        while @level > level
          close_list_item
          close_list
        end
        close_list_item
      end
      @html << "<li>#{contents.join}"
      @open_items[level] = true
    end

    def close_list_item
      @html << "</li>\n" if @open_items.delete(@level)
    end

    def close_list
      @html << @close_tags.pop
      @level -= 1
    end

    #===========================================================================
    # 見出しの横のリンク
    #===========================================================================

    def add_part_links
      links = +''
      if enabled?('partlink')
        links << '<a class="partedit" href="#">TOP</a> '
        links << "<a class=\"partedit\" href=\"#p#{@headline_count - 1}\">↑</a> "
        links << "<a class=\"partedit\" href=\"#p#{@headline_count + 1}\">↓</a> "
      end
      page = @wiki.get_cgi.param('page').to_s
      links << partedit_link(page) if enabled?('partedit') && @wiki.can_modify_page(page)
      @html << "<div class=\"partedit\">#{links}</div>\n" unless links.empty?
    end

    def partedit_link(page)
      number = @partedit_count[page] += 1
      script = @wiki.config('script_name')
      # InterWiki形式の場合は子Wikiのページを編集する
      if page.include?(':')
        path, page = page.split(':')
        script = "#{script}/#{path}"
      end
      "<a class=\"partedit\" href=\"#{script}?action=EDIT&amp;page=#{Util.url_encode(page)}" \
        "&amp;artno=#{number}\" rel=\"nofollow\">編集</a>"
    end
  end
end
