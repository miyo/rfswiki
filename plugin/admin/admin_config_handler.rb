# frozen_string_literal: true

module Plugin
  module Admin
    # 環境設定（config.dat）を変更するアクションハンドラ
    class AdminConfigHandler
      # フォームで設定する項目（ここにない項目は変更せずに残す）
      NAMES = %w[
        site_title admin_name admin_mail admin_mail_pub mail_prefix mail_id mail_remote_addr
        mail_user_agent mail_diff mail_backup_source mail_modified_source pagelist
        site_wiki_format br_mode accept_edit accept_show wikiname auto_keyword_page
        keyword_slash_page accept_attach_delete accept_attach_update session_limit rss_version
        open_new_window inside_same_window partedit partlink redirect refer_level
        accept_user_register display_image
      ].freeze

      # 選択肢ごとにテンプレートのパラメータがある項目 => [パラメータ名, 未設定の場合の値]
      CHOICES = {
        'accept_edit'          => ['ACCEPT_EDIT', 1],
        'accept_show'          => ['ACCEPT_SHOW', 0],
        'accept_attach_delete' => ['ACCEPT_ATTACH_DELETE', 0],
        'accept_attach_update' => ['ACCEPT_ATTACH_UPDATE', 1],
        'refer_level'          => ['REFER_MODE', 0]
      }.freeze

      # 項目名を大文字にしたものと異なるパラメータ名
      PARAM_NAMES = { 'partedit' => 'PART_EDIT', 'partlink' => 'PART_LINK' }.freeze

      def do_action(wiki)
        wiki.set_title('環境設定')
        wiki.get_cgi.submitted?('SAVE') ? save(wiki) : form(wiki)
      end

      private

      def save(wiki)
        values = NAMES.to_h { |name| [name, wiki.get_cgi.param(name).to_s] }
        unless values['session_limit'].to_i.positive?
          return wiki.error(400, 'セッションタイムアウトには1以上の数値を指定してください。')
        end

        old = {}
        Util.sync_update_config(wiki, wiki.config('config_file')) do |config|
          old = config
          config.merge(values)
        end

        # 値が変わった項目について、フック「change_config_項目名」を呼び出す
        values.sort.each do |name, value|
          wiki.do_hook("change_config_#{name}", value, old[name]) if value != old[name].to_s
        end
        wiki.redirect_url(wiki.create_url('action' => 'ADMINCONFIG'))
      end

      def form(wiki)
        config   = Util.load_config_hash(wiki, wiki.config('config_file'))
        template = HTMLTemplate.new("#{wiki.config('tmpl_dir')}/admin_config.tmpl")
        (NAMES - CHOICES.keys - ['site_wiki_format']).each do |name|
          template.param(PARAM_NAMES.fetch(name, name.upcase) => config[name])
        end
        CHOICES.each do |name, (param, default)|
          value = config[name].to_s.empty? ? default : config[name]
          template.param("#{param}_#{value}" => true)
        end

        current = wiki.get_edit_format('config')
        template.param('SITE_WIKI_FORMAT' => wiki.get_format_names.map do |format|
          { 'VALUE' => format, 'SELECT' => format == current }
        end)
        <<~HTML
          <form action="#{wiki.create_url}" method="POST">
          #{template.output}<input type="hidden" name="action" value="ADMINCONFIG">
          </form>
        HTML
      end
    end
  end
end
