# frozen_string_literal: true

require_relative 'help_text'

module Plugin
  module Info
    # プラグインの詳細な説明を表示するアクションハンドラ
    class PluginHelpHandler
      def do_action(wiki)
        name = wiki.get_cgi.param('name').to_s
        help = HelpText.html(wiki, name)
        return wiki.error(404, "#{name}プラグインは存在しません。") if help.nil?

        wiki.set_title("#{name}プラグイン")
        help
      end
    end
  end
end
