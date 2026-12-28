# frozen_string_literal: true

require_relative 'format_base'

module Plugin
  module Format
    # YukiWikiの書式をサポートするフォーマットプラグイン
    class YukiWikiFormat < FormatBase
      TO_PREFIXES = {
        '***' => '!', '**' => '!!', '*' => '!!!',
        '---' => '***', '--' => '**', '-' => '*',
        '>' => '""'
      }.freeze

      FROM_PREFIXES = {
        '!!!' => '*', '!!' => '**', '!' => '***',
        '***' => '---', '**' => '--', '*' => '-',
        '""' => '>'
      }.freeze

      # FSWikiとは、強調（'''）と斜体（''）の記号が逆になっている
      TO_INLINE = [
        [/'''(.+?)'''/, ->(match) { "''#{match[1]}''" }],
        [/''(.+?)''/,   ->(match) { "'''#{match[1]}'''" }]
      ].freeze

      FROM_INLINE = TO_INLINE

      private

      def convert_to_fswiki_paragraph(line)
        line.start_with?('----') ? '----' : super # 水平線
      end

      def convert_from_fswiki_paragraph(line)
        line == '----' ? line : super
      end
    end
  end
end
