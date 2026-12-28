# frozen_string_literal: true

module Plugin
  module Loginstate
    # ログイン状態を表示します。
    #
    #   {{loginstate}}
    #   {{loginstate 未ログイン,管理ユーザ,一般ユーザ}}
    #
    # 引数は適当に省略できます。
    #
    # 空欄としたいときには = としてください。先頭の = は常に除去されます。
    #
    # FSWikiコードとして出力されます。
    class LoginState
      DEFAULTS = ['NOT LOGIN', 'ADMIN', 'USER'].freeze

      # valuesから、現在のユーザ（未ログイン、管理者、一般ユーザ）に対応する値を選ぶ
      def self.select(wiki, values)
        login = wiki.get_login_info
        return values[0].to_s if login.nil?

        values[login['type'].to_i.zero? ? 1 : 2].to_s
      end

      def inline(wiki, *values)
        value = self.class.select(wiki, values)
        value = self.class.select(wiki, DEFAULTS) if value.empty?
        value.delete_prefix('=')
      end
    end
  end
end
