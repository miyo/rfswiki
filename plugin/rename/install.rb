# frozen_string_literal: true

module Plugin
  module Rename
    # ページの名称を変更します。
    class Install
      def self.install(wiki)
        wiki.add_editform_plugin('Plugin::Rename::RenameForm', 10)
        wiki.add_handler('RENAME', 'Plugin::Rename::RenameHandler')
      end
    end
  end
end
