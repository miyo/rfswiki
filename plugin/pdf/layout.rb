# frozen_string_literal: true

require_relative 'document'

module Plugin
  module Pdf
    # 文字列の折り返しと改ページを行い、上から順に配置するクラス
    #
    # 文字列は、Run（同じ書式の文字列）の配列で指定する。
    class Layout
      Run = Struct.new(:text, :url)

      MARGIN    = 72 # 1インチ
      WIDTH     = Document::WIDTH - MARGIN * 2
      BOTTOM    = Document::HEIGHT - MARGIN
      LINK      = '0 0 0.7' # リンクの文字の色
      CELL      = 5         # 表のセルの余白
      NO_START  = "、。，．・：；？！ゝゞ々ー）］｝」』】〉》〕ぁぃぅぇぉっゃゅょゎァィゥェォッャュョヮヵヶ,.:;?!)]}%".chars.freeze
      NO_END    = '（［｛「『【〈《〔([{'.chars.freeze

      def initialize(title)
        @document = Document.new(title)
        new_page
      end

      def output
        @document.output
      end

      # 段落。indentは左の字下げで、firstは1行目だけの字下げ（省略時は同じ）
      def paragraph(runs, font: :mincho, size: 10.5, leading: 1.5, indent: 0, first: indent, space: 2.5, outline: nil)
        lines  = wrap(runs, font, size, WIDTH - indent, first - indent)
        height = size * leading
        @y += space unless @y == MARGIN
        # 見出しだけがページの下に残らないようにする
        reserve(outline ? height * 2 + 20 : height)
        @document.outline(runs.map(&:text).join, outline, @y) if outline
        lines.each_with_index do |line, index|
          reserve(height)
          draw_line(line, MARGIN + (index.zero? ? first : indent), @y + (height + size) / 2 - size * 0.12, font, size)
          @y += height
        end
        @y += space
      end

      # 字下げの部分に記号を付けた段落（リスト用）
      def item(mark, runs, indent)
        paragraph([Run.new(mark), *runs], leading: 1.2, indent: indent + 8, first: indent, space: 1)
      end

      # 表の1行。cellsは、Runの配列の配列
      def table_row(cells, header: false)
        size   = 10.5
        height = size * 1.5
        width  = WIDTH.to_f / cells.size
        lines  = cells.map { |runs| wrap(runs, :mincho, size, width - CELL * 2) }
        # ページに入りきらない行は、複数のページに分ける
        until lines.all?(&:empty?)
          reserve(height + CELL * 2)
          count = [((BOTTOM - @y - CELL * 2) / height).floor, lines.map(&:size).max].min
          parts = lines.map { |cell| cell.shift(count) }
          total = count * height + CELL * 2
          parts.each_with_index { |cell, index| draw_cell(cell, index, width, total, height, size, header) }
          @y += total
        end
      end

      def horizontal_line
        reserve(10)
        @document.line(MARGIN, @y + 5, MARGIN + WIDTH, @y + 5)
        @y += 10
      end

      # 段落の間の空き
      def space(height)
        @y += height unless @y == MARGIN
      end

      def image(data, info)
        # 本文の領域に入りきらない場合は縮小する
        scale  = [1.0, WIDTH.to_f / info[:width], (BOTTOM - MARGIN).to_f / info[:height]].min
        width  = info[:width] * scale
        height = info[:height] * scale
        reserve(height)
        @document.image(MARGIN, @y, width, height, data, info)
        @y += height + 5
      end

      private

      def new_page
        @document.add_page
        @y     = MARGIN
        number = @document.page_count.to_s
        x      = (Document::WIDTH - Document.text_width(number, :gothic, 9)) / 2
        @document.text(x, Document::HEIGHT - MARGIN / 2, number, :gothic, 9)
      end

      def reserve(height)
        new_page if @y + height > BOTTOM + 0.01 && @y > MARGIN
      end

      # 幅に収まるように折り返す。戻り値は行ごとの [文字, URL] の配列。
      # firstは1行目の追加の字下げ。
      def wrap(runs, font, size, width, first = 0)
        lines = [[]]
        used  = first
        runs.flat_map { |run| run.text.each_char.map { |char| [char, run.url] } }.each do |char, url|
          if char == "\n"
            lines << []
            used = 0
            next
          end
          char_width = Document.char_width(char, font, size)
          if used + char_width > width && !lines.last.empty?
            rest = split_line(lines.last, char)
            lines << rest
            next used = 0 if char == ' ' && rest.empty? # 折り返した位置の空白は出力しない

            used = rest.sum { |item, _| Document.char_width(item, font, size) }
          end
          lines.last << [char, url]
          used += char_width
        end
        lines
      end

      # nextの前で改行する場合に、次の行に送る文字をlineから取り除いて返す。
      # 英単語の途中や、句読点の前では改行しない。
      def split_line(line, char)
        chars = line.map(&:first) + [char]
        index = chars.size - 1
        index -= 1 while index.positive? && !breakable?(chars[index - 1], chars[index])
        index.zero? ? [] : line.slice!(index..)
      end

      def breakable?(before, after)
        return false if NO_START.include?(after) || NO_END.include?(before)

        !(before.match?(/[!-~]/) && after.match?(/[!-~]/))
      end

      def draw_line(line, x, y, font, size)
        line.chunk_while { |(_, a), (_, b)| a == b }.each do |items|
          text  = items.map(&:first).join
          url   = items.first.last
          width = Document.text_width(text, font, size)
          @document.text(x, y, text, font, size, url && LINK)
          @document.link(x, y - size * 0.9, width, size * 1.15, url) if url
          x += width
        end
      end

      def draw_cell(lines, index, width, total, height, size, header)
        left = MARGIN + width * index
        @document.rect(left, @y, width, total)
        lines.each_with_index do |line, number|
          x = left + CELL
          # 見出しの行は中央に揃える
          x += (width - CELL * 2 - Document.text_width(line.map(&:first).join, :mincho, size)) / 2 if header
          draw_line(line, x, @y + CELL + height * number + (height + size) / 2 - size * 0.12, :mincho, size)
        end
      end
    end
  end
end
