# frozen_string_literal: true

module Plugin
  module Attach
    # 添付ファイルの保存場所と、操作の権限を扱う関数
    #
    # 添付ファイルは、attach_dirに「ページ名.ファイル名」（それぞれURLエンコード
    # したもの）という名前で保存する。
    module Storage
      module_function

      def path(wiki, page, file)
        "#{wiki.config('attach_dir')}/#{Util.url_encode(page)}.#{Util.url_encode(file)}"
      end

      def exist?(wiki, page, file)
        File.file?(path(wiki, page, file))
      end

      # ページに添付されているファイルの名前の一覧
      def list(wiki, page)
        prefix = "#{Util.url_encode(page)}."
        Dir.children(wiki.config('attach_dir'))
           .select { |entry| entry.start_with?(prefix) }
           .map { |entry| Util.url_decode(entry.delete_prefix(prefix)) }
           .sort_by { |file| Util.to_euc(file) }
      rescue Errno::ENOENT
        []
      end

      def can_delete?(wiki, page)
        permitted?(wiki, page, wiki.config('accept_attach_delete').to_i, 0)
      end

      # 同じ名前のファイルを上書きできるかどうか
      def can_update?(wiki, page)
        config = wiki.config('accept_attach_update').to_s
        permitted?(wiki, page, config.empty? ? 1 : config.to_i, 1)
      end

      # levelが2なら管理者だけ、user_levelならログインユーザだけに許可する
      def permitted?(wiki, page, level, user_level)
        login = wiki.get_login_info
        return false unless wiki.can_modify_page(page)
        return !login.nil? if level == user_level

        level != 2 || (!login.nil? && login['type'].to_i.zero?)
      end
      private_class_method :permitted?
    end
  end
end
