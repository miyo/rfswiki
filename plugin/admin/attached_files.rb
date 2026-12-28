# frozen_string_literal: true

module Plugin
  module Admin
    # ページに添付されたファイルを削除する関数
    module AttachedFiles
      module_function

      def delete(wiki, page)
        dir = wiki.config('attach_dir')
        Dir.glob("#{Util.url_encode(page)}.*", base: dir) { |name| File.unlink("#{dir}/#{name}") }
      end
    end
  end
end
