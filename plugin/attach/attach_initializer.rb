# frozen_string_literal: true

require 'fileutils'

module Plugin
  module Attach
    # 添付ファイル用のディレクトリの初期化と、子Wikiの削除時の処理を行うフックプラグイン
    class AttachInitializer
      def hook(wiki, name)
        case name
        when 'initialize'
          # 子Wikiの場合は、親のWikiの下のディレクトリを使用する
          wiki.set_config('attach_dir', "#{wiki.config('attach_dir')}#{wiki.get_cgi.path_info}")
          FileUtils.mkdir_p(wiki.config('attach_dir'))
        when 'remove_wiki'
          FileUtils.rm_rf("#{wiki.config('attach_dir')}#{wiki.get_cgi.param('path')}")
        end
      end
    end
  end
end
