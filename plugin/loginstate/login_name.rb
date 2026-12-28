# frozen_string_literal: true

require_relative 'login_state'

module Plugin
  module Loginstate
    # ログイン名を表示します。
    #
    #   {{loginname}}
    #   {{loginname 未ログイン,管理ユーザ,一般ユーザ}}
    #
    # 引数は適当に省略できます。
    # ? をおくと、ログイン名に置換されます（? そのものは \? と書きます）。
    #
    # 省略時には名前がでます（未ログイン時は - になります）。
    # 空欄としたいときには = としてください。先頭の = は常に除去されます。
    #
    # FSWikiコードとして出力されます。
    class LoginName
      def inline(wiki, *values)
        name  = wiki.get_login_info&.fetch('id') || '-'
        value = LoginState.select(wiki, values)
        value = '?' if value.empty?
        value.delete_prefix('=').gsub(/\\[\\?@]|\?/) do |mark|
          { '?' => name, '\\@' => '' }.fetch(mark) { mark[1] }
        end
      end
    end
  end
end
