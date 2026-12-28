# frozen_string_literal: true

require_relative '../util'

class Wiki
  ##############################################################################
  #
  # InterWikiName（Wiki::InterWikiからの移植）
  #
  # InterWikiNameページの定義と子Wikiをもとに、[[名前:パラメータ]] や
  # [[表示名|名前:パラメータ]] の形式のリンクを解釈する。
  #
  ##############################################################################
  class InterWiki
    # urlとlabelはリンク先と表示名、postはリンクより後ろの文字列
    Link  = Struct.new(:url, :label, :post)
    Entry = Struct.new(:label, :url, :encoding)

    URL      = %r{(?:(?:https?|ftp|mailto):|(?:/|\./|\.\./)+)[\w.,%~^+\-/?()!$&=:;*#@']*|file:[^\[\]]*}
    ENCODING = /\s*([\w\-]+)/

    # 上から順に試す（$1: 名前、$2: URL、$3: 文字コード）
    DEFINITIONS = [
      /\[([^\[]+?)\|(#{URL})\]#{ENCODING}/,
      /\[([^\[]+?)\|(#{URL})\]/,
      /\[([^\[]+?)\|(.+?)\]#{ENCODING}/,
      /\[([^\[]+?)\|(.+?)\]/
    ].freeze

    def initialize(wiki)
      @wiki    = wiki
      @entries = []
      load_definitions
      add_children(wiki.get_wiki_list, nil)
    end

    def add_inter_wiki(url, label, encoding)
      @entries << Entry.new(label, url, encoding)
    end

    # 文字列の先頭がInterWikiの書式ならLinkを、そうでなければnilを返す
    def find(str)
      return unless str&.start_with?('[[')

      @entries.each do |entry|
        name  = Regexp.escape(entry.label)
        match = /\A\[\[#{name}:(.+?)\]\]/.match(str)
        if match
          return Link.new(entry.url + encode(match[1], entry.encoding),
                          "#{entry.label}:#{match[1]}", match.post_match)
        end

        match = /\A\[\[([^\[]+?)\|#{name}:(.+?)\]\]/.match(str)
        if match
          return Link.new(entry.url + encode(match[2], entry.encoding), match[1], match.post_match)
        end
      end
      nil
    end

    private

    def load_definitions
      return unless @wiki.page_exists('InterWikiName')

      @wiki.get_page('InterWikiName').delete("\r").each_line(chomp: true) do |line|
        next unless line.start_with?('*')

        match = DEFINITIONS.lazy.filter_map { |pattern| pattern.match(line) }.first
        add_inter_wiki(match[2], match[1], match[3] || 'euc') if match
      end
    end

    # 子Wikiを再帰的に追加する（配列は直前の要素の子を表す）
    def add_children(items, parent)
      previous = nil
      items.each do |item|
        if item.is_a?(Array)
          add_children(item, previous)
        else
          previous = parent ? "#{parent}/#{item}" : item
          add_inter_wiki("#{@wiki.config('script_name')}/#{previous}?page=", previous, 'euc')
        end
      end
    end

    # パラメータを指定された文字コードに変換してURLエンコードする
    def encode(str, encoding)
      bytes = case encoding.downcase
              when 'utf8', 'utf-8'                 then str.b
              when 'sjis', 'shift_jis', 'shift-jis' then convert(str, Encoding::Windows_31J)
              when 'jis', 'iso-2022-jp'            then convert(str, Encoding::CP50221)
              else Util.to_euc(str)
              end
      bytes.gsub(/[^ 0-9A-Za-z]/n) { |byte| format('%%%02X', byte.ord) }
           .tr(' ', '+').force_encoding(Encoding::UTF_8)
    end

    def convert(str, encoding)
      str.encode(encoding, undef: :replace, replace: '?').b
    end
  end
end
