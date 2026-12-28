# frozen_string_literal: true

require_relative 'format_base'
require_relative '../../lib/wiki/parser'

module Plugin
  module Format
    # Hikiの書式をサポートするフォーマットプラグイン
    class HikiFormat < FormatBase
      TO_PREFIXES = {
        '!!!' => '!', '!!' => '!!', '!' => '!!!',
        '###' => '+++', '##' => '++', '#' => '+'
      }.freeze

      FROM_PREFIXES = {
        '!!!' => '!', '!!' => '!!', '!' => '!!!',
        '+++' => '###', '++' => '##', '+' => '#'
      }.freeze

      URL = %r{(?:https?|ftp|mailto):#{Wiki::Parser::URL_CHARS}|file:[^\[\]]*|(?:/|\./|\.\./)+#{Wiki::Parser::URL_CHARS}}

      # 別名リンク。ページへのリンクは同じ書式なので変換しない。
      TO_INLINE   = [[/\[\[([^\[]+?)\|(#{URL})\]\]/, ->(match) { "[#{match[1]}|#{match[2]}]" }]].freeze
      FROM_INLINE = [[/\[([^\[]+?)\|(#{URL})\]/, ->(match) { "[[#{match[1]}|#{match[2]}]]" }]].freeze

      private

      # 表は「||a||b||」と「,a,b」の間で変換する
      def convert_to_fswiki_paragraph(line)
        return super unless line.start_with?('||')

        line.delete_prefix('||').split('||').map do |cell|
          cell = convert_to_fswiki_line(cell)
          cell = "\"#{cell.gsub('"', '""')}\"" if cell.match?(/[,"]/)
          ",#{cell}"
        end.join
      end

      def convert_from_fswiki_paragraph(line)
        return super unless line.start_with?(',')

        cells = line.scan(Wiki::Parser::TABLE_CELL).map do |(cell)|
          cell = cell[1..-2].gsub('""', '"') if cell.match?(/\A".*"\z/)
          "||#{convert_from_fswiki_line(cell)}"
        end
        "#{cells.join}||"
      end
    end
  end
end
