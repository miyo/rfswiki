# frozen_string_literal: true

module Plugin
  module Core
    # WikiFarmの設定を行うアクションハンドラ（管理者用）
    class AdminFarmHandler
      # 項目名 => [見出し, 選択肢]
      RADIOS = {
        'usefarm' => ['Farmを使用するかどうか', %w[使用しない 使用する]],
        'create'  => ['Farmの作成許可', %w[誰でも可能 ログイン時のみ可能 管理者のみ可能]],
        'remove'  => ['Farmの削除許可', %w[誰でも可能 ログイン時のみ可能 管理者のみ可能]]
      }.freeze

      CHECKBOXES = {
        'use_template'  => './templateからページをコピーする',
        'search_parent' => './templateがない場合、親にさかのぼって探す',
        'hide_template' => 'Wikiの一覧に./templateを表示しない'
      }.freeze

      def do_action(wiki)
        wiki.set_title('WikiFarmの設定')
        wiki.get_cgi.submitted?('save') ? save_config(wiki) : config_form(wiki)
      end

      private

      def save_config(wiki)
        names = RADIOS.keys + CHECKBOXES.keys
        Util.save_config_hash(wiki, wiki.config('farmconf_file'),
                              names.to_h { |name| [name, wiki.get_cgi.param(name).to_s] })
        wiki.redirect_url(wiki.create_url('action' => 'ADMINFARM'))
      end

      def config_form(wiki)
        config = Util.load_config_hash(wiki, wiki.config('farmconf_file'))
        radios = RADIOS.map do |name, (title, labels)|
          "<h3>#{title}</h3>\n<p>\n#{radio_buttons(name, labels, config[name].to_i)}</p>\n"
        end
        <<~HTML
          <form action="#{wiki.create_url}" method="POST">
          <h2>WikiFarmの設定</h2>
          #{radios.join}<h3>作成時のテンプレート</h3>
          <ul>
          #{checkboxes(config)}</ul>
          <input type="submit" name="save" value="保存">
          <input type="reset" value="リセット">
          <input type="hidden" name="action" value="ADMINFARM">
          </form>
        HTML
      end

      def radio_buttons(name, labels, current)
        labels.each_with_index.map do |label, value|
          id = "#{name}_#{value}"
          "<input type=\"radio\" id=\"#{id}\" name=\"#{name}\" value=\"#{value}\"" \
            "#{' checked' if value == current}><label for=\"#{id}\">#{label}</label>\n"
        end.join
      end

      def checkboxes(config)
        CHECKBOXES.map do |name, label|
          "<li><input type=\"checkbox\" id=\"#{name}\" name=\"#{name}\" value=\"1\"" \
            "#{' checked' if config[name].to_i == 1}><label for=\"#{name}\">#{label}</label></li>\n"
        end.join
      end
    end
  end
end
