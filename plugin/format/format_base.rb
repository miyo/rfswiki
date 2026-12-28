# frozen_string_literal: true

module Plugin
  module Format
    # フォーマットプラグインの基底クラス
    #
    # サブクラスでは以下の定数を定義する。
    #
    # - TO_PREFIXES、FROM_PREFIXES … 行頭の記号の変換（{ 変換前 => 変換後 }。長いものから順に書く）
    # - TO_INLINE、FROM_INLINE … 行の中の書式の変換（[正規表現, 変換後の文字列を返すProc] の配列。
    #   優先するものから順に書く）
    class FormatBase
      # FSWikiの書式に変換する
      def convert_to_fswiki(source)
        convert_lines(source) { |line| convert_to_fswiki_paragraph(line) }
      end

      # FSWikiの書式から変換する
      def convert_from_fswiki(source)
        convert_lines(source) { |line| convert_from_fswiki_paragraph(line) }
      end

      def convert_to_fswiki_line(line)
        convert_inline(line, self.class::TO_INLINE)
      end

      def convert_from_fswiki_line(line)
        convert_inline(line, self.class::FROM_INLINE)
      end

      private

      # プラグインの行とブロックプラグインの中はそのまま残し、ほかの行を変換する
      def convert_lines(source)
        level = 0
        source.split("\n").map do |line|
          if line.start_with?('{{') && line.length > 2
            level += 1 unless line.match?(/.\}\}\z/)
          elsif level.positive?
            level -= 1 if line == '}}'
          else
            line = yield(line)
          end
          "#{line}\n"
        end.join
      end

      def convert_to_fswiki_paragraph(line)
        convert_prefix(line, self.class::TO_PREFIXES) { |text| convert_to_fswiki_line(text) }
      end

      def convert_from_fswiki_paragraph(line)
        convert_prefix(line, self.class::FROM_PREFIXES) { |text| convert_from_fswiki_line(text) }
      end

      def convert_prefix(line, prefixes)
        return line if line.start_with?(' ', "\t") # 整形済みテキスト

        from, to = prefixes.find { |prefix, _| line.start_with?(prefix) }
        from ? "#{to}#{yield(line.delete_prefix(from))}" : yield(line)
      end

      # 最初に一致した規則で変換し、その前後の文字列も同じように変換する
      def convert_inline(line, rules)
        rules.each do |pattern, replace|
          match = pattern.match(line)
          next if match.nil?

          return convert_inline(match.pre_match, rules) + replace.call(match) + convert_inline(match.post_match, rules)
        end
        line
      end
    end
  end
end
