# frozen_string_literal: true

module Plugin
  module Pdf
    # WikiページをPDFとして表示するためのプラグインを提供します。
    class Install
      def self.install(wiki)
        wiki.add_menu('PDF', '', 100, true)
        wiki.add_hook('show', 'Plugin::Pdf::PDFMaker')
        wiki.add_handler('PDF', 'Plugin::Pdf::PDFMaker')
      end
    end
  end
end
