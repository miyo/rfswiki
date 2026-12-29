# frozen_string_literal: true

require_relative '../util'

class Wiki
  ##############################################################################
  #
  # Wikiフォーマットのパーサ（Wiki::Parserからの移植）
  #
  # ソースを解析し、書式に対応したフックメソッドを呼び出す。このクラスを継承して
  # フックメソッドを実装することで、任意の形式に変換できる。
  #
  # l_で始まるメソッドは行の書式に対応し、引数の内容は変換済みの文字列の配列。
  # それ以外は行の中の書式に対応し、変換結果の文字列を返す。
  #
  ##############################################################################
  class Parser
    URL_CHARS = %q([a-zA-Z0-9.,%~^_+\-/?()!&=:;*#@'$]*)

    # 行の中の書式の始まりになりうる文字列
    INLINE_START = /\A(.*?)((?:\{\{|\[\[?|https?:|mailto:|f(?:tp:|ile:)|'''?|==|__|<<).*)\n?\z/

    PAGE_ALIAS = /\A\[\[([^\[]+?)\|([^|\[]+?)\]\]/
    URL_ALIAS  = %r{\A\[([^\[]+?)\|((?:https?|ftp|mailto):#{URL_CHARS}|file:[^\[\]]*|(?:/|\./|\.\./)+#{URL_CHARS})\]}
    URL_LINK   = /\A(?:(?:https?|ftp|mailto):#{URL_CHARS}|file:[^\[\]]*)/
    PAGE_LINK  = /\A\[\[([^|]+?)\]\]/
    ANY_LINK   = /\A\[([^\[]+?)\|(.+?)\]/
    DECORATION = /\A('''?|==|__)(.+?)\1/
    ERROR      = /\A<<(.+?)>>/
    WIKI_NAME  = /[A-Z]+?[a-z]+?(?:[A-Z]+?[a-z]+)+/

    TABLE_CELL = /,\s*("[^"]*(?:""[^"]*)*"|[^,]*)/

    INVALID_LINK = '<<不正なリンクです。>>'

    # trueにすると、見出しにパート編集のリンクを付けない（リンクを出力するパーサだけが使う）
    attr_accessor :no_partedit

    def initialize(wiki)
      @wiki = wiki
      reset_explanation
    end

    # ソースを解析する
    def parse(source)
      start_parse
      source.to_s.delete("\r").split("\n").each { |line| parse_block_line(line) }

      flush_explanation
      # 閉じられていないブロックプラグインは、最後まで書かれたものとして評価する
      finish_block if @block
      end_parse
    end

    # 1行分の文字列を解析し、変換結果の配列を返す
    def parse_line(source)
      result = []
      return result if source.nil?

      pre = +'' # 書式に一致しなかった部分。後でまとめてキーワードを処理する
      until source.empty?
        match = INLINE_START.match(source)
        return result.concat(parse_keyword(pre + source)) unless match

        pre << match[1]
        source = match[2]
        parsed, rest = parse_inline(source)
        if parsed
          result.concat(parse_keyword(pre)).concat(parsed)
          pre = +''
          source = rest
        else
          pre << source[0]
          source = source[1..]
        end
      end
      result.concat(parse_keyword(pre))
    end

    #===========================================================================
    # フックメソッド
    #===========================================================================
    def start_parse; end
    def end_parse; end

    def text(_text); end
    def bold(_text); end
    def italic(_text); end
    def underline(_text); end
    def denialline(_text); end
    def url_anchor(_url, _name = nil); end
    def wiki_anchor(_page, _name = nil); end
    def plugin(_plugin); end
    def error(_message); end

    def l_paragraph; end
    def l_text(_contents); end
    def l_verbatim(_line); end
    def l_headline(_level, _contents); end
    def l_list(_level, _contents); end
    def l_numlist(_level, _contents); end
    def l_line; end
    def l_quotation(_contents); end
    def l_explanation(_term, _description); end
    def l_table(_row); end
    def l_plugin(_plugin); end
    def l_image(_page, _file, _width = nil, _height = nil); end

    private

    #===========================================================================
    # 行の書式
    #===========================================================================

    def parse_block_line(line)
      flush_explanation unless line.start_with?(':')
      return parse_in_block(line) if @block

      case line
      when ''             then l_paragraph
      when /\A\\/         then l_text(parse_line(line[1..]))
      when /\A\{\{(.+)\z/ then parse_plugin_line(line, $1)
      when /\A[ \t]/      then l_verbatim(line)
      when /\A(!{1,3})/   then l_headline(4 - $1.length, parse_line($'))
      when /\A(\*{1,3})/  then l_list($1.length, parse_line($'))
      when /\A(\+{1,3})/  then l_numlist($1.length, parse_line($'))
      when '----'         then l_line
      when /\A""/         then l_quotation(parse_line($'))
      when /\A:.*:/       then parse_explanation(line)
      when /\A,/          then l_table(parse_table_row(line))
      when %r{\A//}       then nil # コメント
      else l_text(parse_line(line))
      end
    end

    # 行頭のプラグイン。textは{{より後ろの部分
    def parse_plugin_line(line, text)
      call = @wiki.parse_inline_plugin(text)
      type = plugin_type(call)
      if type == 'paragraph' && text.end_with?('}}')
        l_plugin(call)
      elsif type == 'block' && !text.match?(/.\}\}\z/)
        call.args.unshift(+'')
        @block       = call
        @block_level = 0
      else
        l_text(parse_line(line))
      end
    end

    # ブロックプラグインの中の行。先頭の引数に追加していく
    def parse_in_block(line)
      if line == '}}'
        return finish_block if @block_level.zero?

        @block_level -= 1
      elsif (match = /\A\{\{(.+)\z/.match(line)) && !match[1].match?(/.\}\}\z/)
        @block_level += 1 if plugin_type(@wiki.parse_inline_plugin(match[1])) == 'block'
      end
      @block.args[0] << line << "\n"
    end

    def finish_block
      call   = @block
      @block = nil
      l_plugin(call)
    end

    def plugin_type(call)
      call && @wiki.get_plugin_info(call.command)&.fetch('type')
    end

    # 「:項目:説明」、または「::項目」に続けて「:::説明」を並べた複数行の形式
    def parse_explanation(line)
      if line.start_with?(':::')
        @description << line[3..]
        return
      end

      flush_explanation unless @term.empty? && @description.empty?
      if line.start_with?('::')
        @term = line[2..]
        @in_explanation = true
      else
        term, description = line[1..].split(':', 2)
        l_explanation(parse_line(term), parse_line(description))
      end
    end

    def flush_explanation
      return unless @in_explanation

      l_explanation(parse_line(@term), parse_line(@description))
      reset_explanation
    end

    def reset_explanation
      @in_explanation = false
      @term           = ''
      @description    = +''
    end

    def parse_table_row(line)
      line += ' ' if line.end_with?(',')
      line.scan(TABLE_CELL).map do |(cell)|
        cell = cell[1..-2].gsub('""', '"') if cell.match?(/\A".*"\z/)
        parse_line(cell)
      end
    end

    #===========================================================================
    # 行の中の書式
    #===========================================================================

    # 先頭の書式を解析し、[変換結果の配列, 残りの文字列] を返す（書式でなければnil）
    def parse_inline(source)
      if source.start_with?('{{')
        parse_inline_plugin(source[2..])
      elsif (link = @wiki.interwiki.find(source))
        [[url_anchor(link.url, link.label)], link.post]
      elsif (match = PAGE_ALIAS.match(source))
        [[wiki_anchor(match[2], match[1])], match.post_match]
      elsif (match = URL_ALIAS.match(source))
        [parse_url(match[2], match[1]), match.post_match]
      elsif (match = URL_LINK.match(source))
        [parse_url(match[0]), match.post_match]
      elsif (match = PAGE_LINK.match(source))
        [[wiki_anchor(match[1])], match.post_match]
      elsif (match = ANY_LINK.match(source))
        [parse_url(match[2], match[1], base_url), match.post_match]
      elsif (match = DECORATION.match(source))
        [[decorate(match[1], match[2])], match.post_match]
      elsif (match = ERROR.match(source))
        [[error(match[1])], match.post_match]
      end
    end

    def parse_inline_plugin(source)
      call = @wiki.parse_inline_plugin(source)
      # プラグインの書式になっていない場合は、{{を文字として扱う
      return [['{{'], source] if call.nil?

      parsed = if plugin_type(call) == 'inline'
                 Array(plugin(call))
               else
                 parse_line("<<#{call.command}プラグインは存在しません。>>")
               end
      [parsed, call.post.to_s]
    end

    def decorate(mark, content)
      case mark
      when "'''" then bold(content)
      when "''"  then italic(content)
      when '__'  then underline(content)
      else denialline(content)
      end
    end

    def parse_url(url, label = nil, base = '')
      if url.include?('"') || url.include?('><') || url.include?('javascript:')
        parse_line(INVALID_LINK)
      else
        [url_anchor(base + url, label)]
      end
    end

    # [表示名|パス] のパスの基準となるURL
    def base_url
      cgi  = @wiki.get_cgi
      host = @wiki.config('server_host').to_s
      base = if host.empty?
               cgi.url(path_info: true)
             else
               host + cgi.url(absolute: true, path_info: true)
             end
      "#{base}/../"
    end

    # キーワードとWikiNameを処理する
    def parse_keyword(source)
      result = []
      until source.empty?
        if (link = @wiki.keyword.find(source))
          result.concat(parse_keyword(link.pre))
          result << (link.url ? url_anchor(link.url, link.label) : wiki_anchor(link.page, link.label))
          source = link.post
        elsif @wiki.config('wikiname').to_i == 1 && (match = WIKI_NAME.match(source))
          result.concat(parse_keyword(match.pre_match))
          result << wiki_anchor(match[0])
          source = match.post_match
        else
          result << text(source)
          break
        end
      end
      result
    end
  end
end
