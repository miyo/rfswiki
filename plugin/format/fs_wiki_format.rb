# frozen_string_literal: true

module Plugin
  module Format
    # FSWikiの書式をサポートするフォーマットプラグイン
    #
    # 他の書式とインターフェースをあわせるためのクラスで、実際に変換は行わない。
    class FSWikiFormat
      def convert_to_fswiki(source)
        source
      end

      def convert_from_fswiki(source)
        source
      end

      alias convert_to_fswiki_line convert_to_fswiki
      alias convert_from_fswiki_line convert_from_fswiki
    end
  end
end
