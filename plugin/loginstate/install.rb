# frozen_string_literal: true

module Plugin
  module Loginstate
    # ログイン状態を表示するインラインプラグインを提供します。
    class Install
      def self.install(wiki)
        wiki.add_inline_plugin('loginstate', 'Plugin::Loginstate::LoginState', 'WIKI')
        wiki.add_inline_plugin('loginname',  'Plugin::Loginstate::LoginName',  'WIKI')
      end
    end
  end
end
