# frozen_string_literal: true

module Plugin
  module Admin
    # ユーザ情報のファイル（user.dat）を読み書きする関数
    #
    # ファイルの内容は { ID => "暗号化したパスワード<タブ>種別" } の形式。
    # 種別は0が管理者、1が一般ユーザ。
    module UserFile
      module_function

      # { ID => [暗号化したパスワード, 種別] } の形で読み込む
      def load(wiki)
        Util.load_config_hash(wiki, wiki.config('userdat_file')).transform_values { |value| parse(value) }
      end

      # ブロックに渡されたHash（loadと同じ形式）への変更を保存する
      def update(wiki)
        Util.sync_update_config(wiki, wiki.config('userdat_file')) do |hash|
          users = hash.transform_values { |value| parse(value) }
          yield users
          users.transform_values { |values| values.join("\t") }
        end
      end

      def valid_id?(id)
        id.match?(/\A[a-zA-Z0-9\-_]+\z/)
      end

      # 半角の英数字と記号だけを使える
      def valid_password?(pass)
        pass.match?(/\A[!-~]+\z/)
      end

      # idのユーザのほかに管理者がいるかどうか
      def other_admin?(users, id)
        users.any? { |key, (_pass, type)| key != id && type.to_i.zero? }
      end

      def parse(value)
        pass, type = value.split("\t")
        [pass, type.to_s]
      end
      private_class_method :parse
    end
  end
end
