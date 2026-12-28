# frozen_string_literal: true

require_relative '../util'

class Wiki
  ##############################################################################
  #
  # キーワードの自動リンク（Wiki::Keywordからの移植）
  #
  # ページ名とKeywordページで定義された語句を、文章の中から探す。
  # 原版はキーワードの正規表現をファイルにキャッシュしていたが、Rubyでは
  # 組み立てが十分に速いので、キャッシュせず毎回作成する。
  #
  ##############################################################################
  class Keyword
    # urlとpageはどちらか一方だけが設定される。preとpostは前後の文字列
    Link = Struct.new(:pre, :label, :url, :page, :post)

    # 英数字で始まる（終わる）キーワードは、単語の途中には一致させない
    WORD_START = '(?<![A-Za-z0-9_])'
    WORD_END   = '(?![A-Za-z0-9_])'

    URL_LINK = %r{\A\[([^\[]+?)\|((?:(?:https?|ftp|mailto):|(?:/|\./|\.\./)+)[a-zA-Z0-9.,%~^_+\-/?()!&=:;*#@'$]*|file:[^\[\]]*)\]}

    def initialize(wiki, interwiki)
      @wiki      = wiki
      @interwiki = interwiki
      @urls      = {}
      @pages     = {}
      @regexp    = build_regexp
    end

    # 文字列の中から最初のキーワードを探し、Link（なければnil）を返す
    def find(str)
      pos = 0
      while @regexp && (match = @regexp.match(str, pos))
        label = match[0]
        url   = @urls[label]
        page  = @pages[label] || (label if url.nil? && visible_page?(label))
        return Link.new(match.pre_match, label, url, page, match.post_match) if url || page

        pos = match.begin(0) + 1
      end
      nil
    end

    private

    def visible_page?(page)
      @wiki.page_exists(page) && @wiki.can_show(page)
    end

    def build_regexp
      max_level = @wiki.get_can_show_max
      return if max_level.negative? # 全ページ閲覧不可

      load_keyword_page
      labels = @urls.keys
      labels.concat(@pages.select { |_, page| @wiki.get_page_level(page) <= max_level }.keys)
      labels.concat(auto_link_pages(max_level))
      return if labels.empty?

      # 長いものを優先する
      Regexp.new(labels.uniq.sort_by { |label| -label.length }.map { |label| pattern(label) }.join('|'))
    end

    def pattern(label)
      "#{WORD_START if label.match?(/\A\w/)}#{Regexp.escape(label)}#{WORD_END if label.match?(/\w\z/)}"
    end

    # 自動リンクの対象となるページ名
    def auto_link_pages(max_level)
      return [] unless @wiki.config('auto_keyword_page').to_i == 1

      pages = @wiki.get_page_list
      pages = pages.reject { |page| page.include?('/') } unless @wiki.config('keyword_slash_page') == '1'
      pages.select { |page| @wiki.get_page_level(page) <= max_level }
    end

    # Keywordページの「*」で始まる行に書かれたリンクをキーワードとする
    def load_keyword_page
      return unless @wiki.page_exists('Keyword')

      @wiki.get_page('Keyword').delete("\r").each_line(chomp: true) do |line|
        parse_line(line) if line.start_with?('*')
      end
    end

    def parse_line(source)
      while (start = source.index('['))
        source = source[start..]
        if (match = URL_LINK.match(source))
          add_url(match[1], match[2])
          source = match.post_match
        elsif (link = @interwiki.find(source))
          add_url(link.label, link.url)
          source = link.post
        elsif (match = /\A\[\[([^\[]+?)\|(.+?)\]\]/.match(source))
          add_page(match[1], match[2])
          source = match.post_match
        elsif (match = /\A\[([^\[]+?)\|(.+?)\]/.match(source))
          add_url(match[1], match[2])
          source = match.post_match
        else
          source = source[1..]
        end
      end
    end

    # 同じ語句が複数定義されている場合は、後の定義を優先する
    def add_url(label, url)
      @pages.delete(label)
      @urls[label] = url
    end

    def add_page(label, page)
      @urls.delete(label)
      @pages[label] = page
    end
  end
end
