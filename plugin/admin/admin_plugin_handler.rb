# frozen_string_literal: true

module Plugin
  module Admin
    # 使用するプラグインを選択するアクションハンドラ
    class AdminPluginHandler
      # 無効にするとこの画面を使えなくなるので、常に有効にするプラグイン
      REQUIRED = %w[admin core].freeze

      def do_action(wiki)
        wiki.set_title('プラグイン設定')
        wiki.get_cgi.submitted?('SAVE') ? save(wiki) : form(wiki)
      end

      private

      def save(wiki)
        selected = plugins(wiki) & (REQUIRED + wiki.get_cgi.params('plugin'))
        Util.save_config_text(wiki, wiki.config('plugin_file'), selected.map { |name| "#{name}\n" }.join)
        wiki.redirect_url(wiki.create_url('action' => 'ADMINPLUGIN'))
      end

      def form(wiki)
        enabled = Util.load_config_text(wiki, wiki.config('plugin_file')).split("\n")
        rows = plugins(wiki).map do |name|
          state = if REQUIRED.include?(name) then ' checked disabled'
                  elsif enabled.include?(name) then ' checked'
                  end
          "<tr><td><input type=\"checkbox\" name=\"plugin\" value=\"#{name}\"#{state}></td>" \
            "<td>#{name}</td><td>#{Util.escape_html(description(wiki, name))}</td></tr>\n"
        end
        <<~HTML
          <h2>プラグインの設定</h2>
          <form action="#{wiki.create_url}" method="POST">
          <table>
          <tr><th><br></th><th>プラグイン</th><th>説明</th></tr>
          #{rows.join}</table>
          <input type="submit" name="SAVE" value=" 保 存 ">
          <input type="reset" value="リセット">
          <input type="hidden" name="action" value="ADMINPLUGIN">
          </form>
        HTML
      end

      # install.rbがあるプラグインの名前
      def plugins(wiki)
        Dir.glob('*/install.rb', base: "#{wiki.config('plugin_dir')}/plugin")
           .map { |file| File.dirname(file) }.grep(/\A\w+\z/).sort
      end

      # install.rbのクラスの直前に書かれているコメント
      def description(wiki, name)
        file  = "#{wiki.config('plugin_dir')}/plugin/#{name}/install.rb"
        lines = File.readlines(file, encoding: 'UTF-8', chomp: true)
        index = lines.index { |line| line.match?(/\A\s*class Install\b/) } || 0
        lines.first(index).reverse.take_while { |line| line.match?(/\A\s*#/) }
             .reverse.map { |line| line.sub(/\A\s*#+\s*/, '') }.join
      end
    end
  end
end
