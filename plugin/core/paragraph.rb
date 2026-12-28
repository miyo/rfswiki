# frozen_string_literal: true

module Plugin
  module Core
    # 編集用のリンクが付かない見出しを出力するパラグラフプラグイン
    #
    #   {{paragraph レベル(1～3),見出し}}
    class Paragraph
      def paragraph(wiki, level, title)
        return failure('レベルが指定されていません。') if level.to_s.empty?
        return failure('レベルは1～3までの値しか指定できません。') unless level.to_i.between?(1, 3)
        return failure('パラグラフが指定されていません。') if title.to_s.empty?

        parser = wiki.get_current_parser
        parser.no_partedit = true
        begin
          parser.parse("#{'!' * level.to_i}#{title}\n")
        ensure
          parser.no_partedit = false
        end
        nil
      end

      private

      def failure(message)
        Util.paragraph_error(message, 'WIKI')
      end
    end
  end
end
