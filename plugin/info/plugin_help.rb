# frozen_string_literal: true

require_relative 'help_text'

module Plugin
  module Info
    # プラグインの簡易ヘルプを表示します。
    #
    #   {{pluginhelp}}
    #
    # とするとインストールされているプラグインの一覧と簡単な
    # 説明が一覧表示されます。プラグイン名をクリックすると
    # そのプラグインの詳細な説明が表示されます。
    #
    # また、オプションでプラグイン名を指定すると、
    # そのプラグインのヘルプを表示することができます。
    #
    #   {{pluginhelp プラグイン名,プラグイン名,...}}
    class PluginHelp
      def paragraph(wiki, *names)
        return all_plugins(wiki) if names.empty?

        items = names.map do |name|
          help = HelpText.html(wiki, name) ||
                 "<font class=\"error\">{{#{Util.escape_html(name)}}}プラグインは存在しません。</font>"
          "<dt>#{Util.escape_html(name)}</dt>\n<dd>#{help}</dd>\n"
        end
        "<dl>\n#{items.join}</dl>\n"
      end

      private

      def all_plugins(wiki)
        wiki.plugins.keys.sort.map do |name|
          url = wiki.create_url('action' => 'PLUGINHELP', 'name' => name)
          "<dl><dt><a href=\"#{url}\">#{Util.escape_html(name)}</a></dt>" \
            "<dd>#{Util.escape_html(HelpText.summary(wiki, name))}</dd></dl>\n"
        end.join
      end
    end
  end
end
