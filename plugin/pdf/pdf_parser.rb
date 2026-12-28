# frozen_string_literal: true

require_relative 'layout'
require_relative '../../lib/wiki/parser'

module Plugin
  module Pdf
    # WikiフォーマットをPDFに変換するパーサ
    #
    # 出力がHTML形式のプラグインは無視する。
    class PDFParser < Wiki::Parser
      INDENT = 20

      HEADLINES = {
        1 => { font: :gothic, size: 15.5 },
        2 => { font: :gothic, size: 12.5 },
        3 => { font: :gothic, size: 11.5 }
      }.freeze

      def initialize(wiki)
        super
        @layout  = Layout.new(wiki.get_cgi.param('page').to_s)
        @text    = [] # 出力していない段落
        @pre     = [] # 出力していない整形済みテキストの行
        @numbers = Hash.new(0)
        @last    = nil # 直前の書式
      end

      # PDFのバイト列
      def output
        @layout.output
      end

      # プラグインの中から呼び出された場合も含め、残っている内容を出力する
      def end_parse
        flush
        @numbers.clear
      end

      #===========================================================================
      # 行の書式
      #===========================================================================

      def l_headline(level, contents)
        start(:headline)
        runs = runs(contents)
        runs.unshift(Layout::Run.new('■')) if level == 3
        @layout.paragraph(runs, **HEADLINES.fetch(level), leading: 1.2, space: 8, outline: level - 1)
      end

      def l_list(level, contents)
        start(:list)
        @layout.item('・', runs(contents), level * INDENT)
      end

      def l_numlist(level, contents)
        start(:list, numbers: true)
        @numbers.delete_if { |key, _| key > level }
        @numbers[level] += 1
        @layout.item("#{@numbers[level]}. ", runs(contents), level * INDENT)
      end

      def l_paragraph
        start(:paragraph)
      end

      def l_verbatim(line)
        start(:pre) unless @last == :pre
        @pre << line.sub(/\A\s/, '').gsub("\t", '    ').rstrip
      end

      def l_text(contents)
        start(:text) unless @last == :text
        @text.concat(runs(contents))
        @text << Layout::Run.new("\n") if @wiki.config('br_mode').to_i == 1
      end

      def l_table(row)
        header = @last != :table
        start(:table)
        @layout.space(5) if header
        @layout.table_row(row.map { |cell| runs(cell) }, header: header)
      end

      def l_explanation(term, description)
        start(:explanation)
        @layout.paragraph(runs(term))
        @layout.paragraph(runs(description), leading: 1.2, indent: INDENT)
      end

      def l_quotation(contents)
        start(:quote)
        @layout.paragraph(runs(contents), leading: 1.2, indent: INDENT)
      end

      def l_line
        start(:line)
        @layout.horizontal_line
      end

      def l_plugin(plugin)
        return unless wiki_format?(plugin)

        flush
        @last = nil
        @wiki.process_plugin(plugin, self)
      end

      # JPEG形式の画像だけに対応する
      def l_image(page, file, _width = nil, _height = nil)
        path = "#{@wiki.config('attach_dir')}/#{Util.url_encode(page)}.#{Util.url_encode(file)}"
        return unless file.match?(/\.jpe?g\z/i) && File.file?(path)

        start(:image)
        data = File.binread(path)
        info = JPEG.info(data)
        @layout.image(data, info) if info
      end

      #===========================================================================
      # 行の中の書式（戻り値はRunの配列）
      #===========================================================================

      # EUC-JPにない文字は、ページのファイルに数値文字参照（&#12345;）で保存されている
      def text(text)
        text = text.gsub(/&#(\d{2,6});/) do |reference|
          code = $1.to_i
          code.between?(0x20, 0xD7FF) || code.between?(0xE000, 0x10FFFF) ? [code].pack('U') : reference
        end
        [Layout::Run.new(text)]
      end

      # 文字の装飾には対応しない
      def bold(text)
        parse_line(text)
      end

      alias italic bold
      alias underline bold
      alias denialline bold
      alias error text

      def url_anchor(url, name = nil)
        [Layout::Run.new(name.to_s.empty? ? url : name, url)]
      end

      def wiki_anchor(page, name = nil)
        url = "#{@wiki.get_cgi.url(path_info: true)}?page=#{Util.url_encode(page)}"
        [Layout::Run.new(name.to_s.empty? ? page : name, url)]
      end

      def plugin(plugin)
        wiki_format?(plugin) ? @wiki.process_plugin(plugin, self) : []
      end

      private

      def wiki_format?(plugin)
        @wiki.get_plugin_info(plugin.command)&.fetch('format') == 'WIKI'
      end

      # 変換済みの内容（入れ子の配列）をRunの配列にする
      def runs(contents)
        contents.flatten.compact.map { |item| item.is_a?(String) ? Layout::Run.new(item) : item }
      end

      # 新しい書式の行を始める
      def start(type, numbers: false)
        flush
        @numbers.clear unless numbers
        @layout.space(6) if @last && @last != type && @last != :headline
        @last = type
      end

      def flush
        unless @text.empty?
          @layout.paragraph(@text)
          @text = []
        end
        return if @pre.empty?

        @layout.paragraph([Layout::Run.new(@pre.join("\n"))], font: :fixed, size: 8.5, leading: 1.2, indent: INDENT)
        @pre = []
      end
    end
  end
end
