# frozen_string_literal: true

require 'zlib'

module Plugin
  module Pdf
    # PDFファイルを組み立てるクラス
    #
    # 座標は左上を原点とし、単位はポイント。日本語のフォントは埋め込まず、
    # 閲覧ソフトの標準の明朝体とゴシック体で表示する。
    class Document
      WIDTH  = 595 # A4 210mm x 297mm
      HEIGHT = 842

      # 欧文の文字幅（0x20～0x7E。フォントサイズの1/1000が単位）
      TIMES = [
        250, 333, 408, 500, 500, 833, 778, 180, 333, 333, 500, 564, 250, 333, 250, 278,
        500, 500, 500, 500, 500, 500, 500, 500, 500, 500, 278, 278, 564, 564, 564, 444,
        921, 722, 667, 667, 722, 611, 556, 722, 722, 333, 389, 722, 611, 889, 722, 722,
        556, 722, 667, 556, 611, 722, 722, 944, 722, 722, 611, 333, 278, 333, 469, 500,
        333, 444, 500, 444, 500, 444, 333, 500, 500, 278, 278, 500, 278, 778, 500, 500,
        500, 500, 333, 389, 278, 500, 500, 722, 500, 500, 444, 480, 200, 480, 541
      ].freeze
      HELVETICA = [
        278, 278, 355, 556, 556, 889, 667, 191, 333, 333, 389, 584, 278, 333, 278, 278,
        556, 556, 556, 556, 556, 556, 556, 556, 556, 556, 278, 278, 584, 584, 584, 556,
        1015, 667, 667, 722, 722, 667, 611, 778, 722, 278, 500, 667, 556, 833, 722, 778,
        667, 778, 722, 667, 611, 722, 667, 944, 667, 667, 611, 278, 278, 278, 469, 556,
        333, 556, 556, 500, 556, 556, 278, 556, 556, 222, 222, 500, 222, 833, 556, 556,
        556, 556, 333, 500, 278, 556, 500, 722, 500, 500, 500, 334, 260, 334, 584
      ].freeze

      # 書体 => [欧文フォント, 欧文の文字幅, 和文フォント]
      FONTS = {
        mincho: ['Times-Roman', TIMES, 'Ryumin-Light'],
        gothic: ['Helvetica', HELVETICA, 'GothicBBB-Medium'],
        fixed:  ['Courier', [600] * 95, 'GothicBBB-Medium'] # 整形済みテキスト用
      }.freeze

      ASCII     = /[\x20-\x7e]/
      HALF_KANA = /[｡-ﾟ]/

      # 文字の幅
      def self.char_width(char, font, size)
        width = if char.match?(ASCII) then FONTS.fetch(font)[1][char.ord - 0x20]
                elsif char.match?(HALF_KANA) then 500
                else 1000
                end
        width * size / 1000.0
      end

      def self.text_width(text, font, size)
        text.each_char.sum { |char| char_width(char, font, size) }
      end

      def initialize(title)
        @title    = title
        @objects  = [] # オブジェクトの内容（番号は添字 + 1）
        @pages    = []
        @outlines = [] # [タイトル, 階層, ページの番号, y座標]
        @images   = {}
        @catalog  = reserve
        @tree     = reserve
        @fonts    = add_fonts
      end

      def add_page
        @pages << { content: +'', links: [], images: {} }
      end

      def page_count
        @pages.size
      end

      # yはベースラインの位置
      def text(x, y, text, font, size, color = nil)
        out = +"BT\n"
        out << "#{color} rg\n" if color
        out << "1 0 0 1 #{num(x)} #{num(HEIGHT - y)} Tm\n"
        text.each_char.chunk { |char| char.match?(ASCII) }.each do |ascii, chars|
          name, body = ascii ? ["#{font}A", literal(chars.join)] : ["#{font}J", utf16(chars.join)]
          out << "/#{name} #{num(size)} Tf #{body} Tj\n"
        end
        out << "0 0 0 rg\n" if color
        current[:content] << out << "ET\n"
      end

      def line(x1, y1, x2, y2)
        current[:content] << "0.5 w #{num(x1)} #{num(HEIGHT - y1)} m #{num(x2)} #{num(HEIGHT - y2)} l S\n"
      end

      def rect(x, y, width, height)
        current[:content] << "0.5 w #{num(x)} #{num(HEIGHT - y - height)} #{num(width)} #{num(height)} re S\n"
      end

      # URLへのリンクを張る
      def link(x, y, width, height, url)
        area = [x, HEIGHT - y - height, x + width, HEIGHT - y].map { |value| num(value) }.join(' ')
        current[:links] << add("<< /Type /Annot /Subtype /Link /Rect [#{area}] /Border [0 0 0] " \
                               "/A << /S /URI /URI #{literal(url.gsub(/[^\x21-\x7e]/) { |c| Util.url_encode(c) })} >> >>")
      end

      # しおりを追加する（levelは0～）
      def outline(title, level, y)
        @outlines << [title, level, @pages.size - 1, y]
      end

      # JPEG画像。infoはJPEG.infoの戻り値
      def image(x, y, width, height, data, info)
        name = (@images[data.hash] ||= ["I#{@images.size + 1}", add_image(data, info)]).first
        current[:images][name] = @images[data.hash].last
        current[:content] << "q #{num(width)} 0 0 #{num(height)} #{num(x)} #{num(HEIGHT - y - height)} cm /#{name} Do Q\n"
      end

      # PDFのバイト列
      def output
        add_page if @pages.empty?
        ids = @pages.map { reserve }
        @pages.zip(ids) { |page, id| set(id, page_object(page)) }
        set(@tree, "<< /Type /Pages /Count #{ids.size} /Kids [#{ids.map { |id| "#{id} 0 R" }.join(' ')}] >>")
        root = add_outlines(ids)
        set(@catalog, "<< /Type /Catalog /Pages #{@tree} 0 R" \
                      "#{" /Outlines #{root} 0 R /PageMode /UseOutlines" if root} >>")
        info = add("<< /Title #{utf16(@title, bom: true)} /Producer (RubyFreeStyleWiki) >>")
        serialize(info)
      end

      private

      def current
        @pages.last
      end

      def num(value)
        format('%.2f', value).sub(/\.?0+\z/, '')
      end

      def literal(text)
        "(#{text.gsub(/[\\()]/) { |char| "\\#{char}" }})"
      end

      def utf16(text, bom: false)
        "<#{'FEFF' if bom}#{text.encode(Encoding::UTF_16BE, undef: :replace).unpack1('H*').upcase}>"
      end

      #=====================================================================
      # オブジェクト
      #=====================================================================

      def reserve
        @objects << nil
        @objects.size
      end

      def set(id, body)
        @objects[id - 1] = body.b
      end

      def add(body)
        reserve.tap { |id| set(id, body) }
      end

      def stream(data, dictionary = '')
        "<< #{dictionary} /Length #{data.bytesize} >>\nstream\n".b + data.b + "\nendstream".b
      end

      def add_fonts
        FONTS.flat_map do |key, (latin, _, japanese)|
          descriptor = add("<< /Type /FontDescriptor /FontName /#{japanese} /Flags #{key == :mincho ? 6 : 4} " \
                           '/FontBBox [-170 -331 1024 903] /ItalicAngle 0 /Ascent 880 /Descent -120 ' \
                           '/CapHeight 709 /StemV 80 >>')
          # W: 半角カナ（CID 231～632）の幅
          child = add("<< /Type /Font /Subtype /CIDFontType0 /BaseFont /#{japanese} " \
                      '/CIDSystemInfo << /Registry (Adobe) /Ordering (Japan1) /Supplement 2 >> ' \
                      "/FontDescriptor #{descriptor} 0 R /DW 1000 /W [231 632 500] >>")
          [["#{key}A", add("<< /Type /Font /Subtype /Type1 /BaseFont /#{latin} /Encoding /WinAnsiEncoding >>")],
           ["#{key}J", add("<< /Type /Font /Subtype /Type0 /BaseFont /#{japanese}-UniJIS-UTF16-H " \
                           "/Encoding /UniJIS-UTF16-H /DescendantFonts [#{child} 0 R] >>")]]
        end.to_h
      end

      def add_image(data, info)
        space  = { 1 => 'DeviceGray', 3 => 'DeviceRGB', 4 => 'DeviceCMYK' }.fetch(info[:components])
        decode = ' /Decode [1 0 1 0 1 0 1 0]' if info[:components] == 4 # CMYKのJPEGは値が反転している
        add(stream(data, "/Type /XObject /Subtype /Image /Width #{info[:width]} /Height #{info[:height]} " \
                         "/ColorSpace /#{space} /BitsPerComponent 8 /Filter /DCTDecode#{decode}"))
      end

      def page_object(page)
        content = add(stream(Zlib::Deflate.deflate(page[:content]), '/Filter /FlateDecode'))
        dictionary = ->(items) { items.map { |name, id| "/#{name} #{id} 0 R" }.join(' ') }
        "<< /Type /Page /Parent #{@tree} 0 R /MediaBox [0 0 #{WIDTH} #{HEIGHT}] /Contents #{content} 0 R " \
          "/Resources << /Font << #{dictionary.(@fonts)} >> /XObject << #{dictionary.(page[:images])} >> >> " \
          "/Annots [#{page[:links].map { |id| "#{id} 0 R" }.join(' ')}] >>"
      end

      # しおりの階層を作成し、ルートのオブジェクトの番号を返す（しおりがなければnil）
      def add_outlines(page_ids)
        return if @outlines.empty?

        root  = { id: reserve, children: [] }
        stack = [[-1, root]]
        @outlines.each do |title, level, page, y|
          stack.pop while stack.last.first >= level
          node = { id: reserve, children: [], title: title, page: page_ids[page], y: y }
          stack.last.last[:children] << node
          stack << [level, node]
        end
        write_outline(root)
        root[:id]
      end

      # 子孫の数を返す
      def write_outline(node, parent = nil, before = nil, after = nil)
        children = node[:children]
        count    = children.size
        children.each_with_index do |child, index|
          previous = children[index - 1] if index.positive?
          count += write_outline(child, node, previous, children[index + 1])
        end
        body = +''
        if parent
          body << "/Title #{utf16(node[:title], bom: true)} /Parent #{parent[:id]} 0 R " \
                  "/Dest [#{node[:page]} 0 R /XYZ 0 #{num(HEIGHT - node[:y])} 0]"
        end
        body << " /Prev #{before[:id]} 0 R" if before
        body << " /Next #{after[:id]} 0 R" if after
        unless children.empty?
          body << " /First #{children.first[:id]} 0 R /Last #{children.last[:id]} 0 R /Count #{count}"
        end
        set(node[:id], "<< #{body} >>")
        count
      end

      def serialize(info)
        out     = "%PDF-1.5\n%\xE2\xE3\xCF\xD3\n".b
        offsets = @objects.each.with_index(1).map do |body, id|
          offset = out.bytesize
          out << "#{id} 0 obj\n".b << body << "\nendobj\n".b
          offset
        end
        start = out.bytesize
        out << "xref\n0 #{offsets.size + 1}\n0000000000 65535 f \n"
        offsets.each { |offset| out << format("%010d 00000 n \n", offset) }
        out << "trailer\n<< /Size #{offsets.size + 1} /Root #{@catalog} 0 R /Info #{info} 0 R >>\n" \
               "startxref\n#{start}\n%%EOF\n"
      end
    end

    # JPEGファイルの情報を読み取る関数
    module JPEG
      module_function

      # 幅、高さ、色の成分の数を持つHash（JPEGファイルでなければnil）
      def info(data)
        return unless data.b.start_with?("\xFF\xD8".b)

        position = 2
        while position + 9 < data.bytesize && data.getbyte(position) == 0xFF
          marker = data.getbyte(position + 1)
          if marker == 0xFF # 詰め物
            position += 1
          elsif marker.between?(0xC0, 0xCF) && ![0xC4, 0xC8, 0xCC].include?(marker)
            height, width, components = data.byteslice(position + 5, 5).unpack('nnC')
            valid = height.positive? && width.positive? && [1, 3, 4].include?(components)
            return valid ? { width: width, height: height, components: components } : nil
          else
            position += 2 + data.byteslice(position + 2, 2).unpack1('n')
          end
        end
      end
    end
  end
end
