# frozen_string_literal: true

module Plugin
  module Editlog
    # ユーザごとに編集回数を記録し、表示するためのプラグインを提供します。
    class Install
      def self.install(wiki)
        wiki.add_hook('save_after', 'Plugin::Editlog::EditLog')
        wiki.add_hook('delete',     'Plugin::Editlog::EditLog')
        wiki.add_paragraph_plugin('actives',  'Plugin::Editlog::Actives',  'WIKI')
        wiki.add_paragraph_plugin('lastedit', 'Plugin::Editlog::LastEdit', 'WIKI')
      end
    end
  end
end
