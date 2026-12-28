# frozen_string_literal: true

require 'fileutils'
require_relative 'storage'

module Plugin
  module Attach
    # ページのリネームとコピーのときに、添付ファイルをコピーするフックプラグイン
    class AttachRename
      def hook(wiki, _name)
        page     = wiki.get_cgi.param('page')
        new_page = wiki.get_cgi.param('newpage')
        Storage.list(wiki, page).each do |file|
          FileUtils.cp(Storage.path(wiki, page, file), Storage.path(wiki, new_page, file))
        end
      end
    end
  end
end
