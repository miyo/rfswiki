# frozen_string_literal: true

module Plugin
  module Admin
    # テーマとスタイルを設定するアクションハンドラ
    class AdminStyleHandler
      def do_action(wiki)
        wiki.set_title('スタイル設定')
        wiki.get_cgi.submitted?('SAVE') ? save(wiki) : form(wiki)
      end

      private

      def save(wiki)
        theme, site, outer_css, usercss =
          %w[theme site_tmpl_theme outer_css usercss].map { |name| wiki.get_cgi.param(name).to_s }
        # 存在しないサイトテンプレートを設定すると、どの画面も表示できなくなる
        unless site_templates(wiki).include?(site) && ['', *themes(wiki)].include?(theme)
          return wiki.error(400, 'サイトテンプレートまたはテーマが存在しません。')
        end

        Util.sync_update_config(wiki, wiki.config('config_file')) do |config|
          config.merge('theme' => theme, 'outer_css' => outer_css, 'site_tmpl_theme' => site)
        end
        Util.save_config_text(wiki, wiki.config('usercss_file'), usercss)
        wiki.redirect_url(wiki.create_url('action' => 'ADMINSTYLE'))
      end

      def form(wiki)
        config   = Util.load_config_hash(wiki, wiki.config('config_file'))
        template = HTMLTemplate.new("#{wiki.config('tmpl_dir')}/admin_style.tmpl")
        template.param('THEME'           => options(themes(wiki), config['theme']),
                       'NO_THEME'        => config['theme'].to_s.empty?,
                       'SITE_TMPL_THEME' => options(site_templates(wiki), config['site_tmpl_theme']),
                       'OUTER_CSS'       => config['outer_css'],
                       'USERCSS'         => Util.load_config_text(wiki, wiki.config('usercss_file')))
        <<~HTML
          <form action="#{wiki.create_url}" method="POST">
          #{template.output}<input type="hidden" name="action" value="ADMINSTYLE">
          </form>
        HTML
      end

      def options(names, current)
        names.map { |name| { 'VALUE' => name, 'SELECT' => name == current } }
      end

      def themes(wiki)
        names_in(wiki.config('theme_dir'), 'css')
      end

      def site_templates(wiki)
        names_in("#{wiki.config('tmpl_dir')}/site", 'tmpl')
      end

      # 「名前/名前.拡張子」のファイルがあるディレクトリの名前
      def names_in(dir, ext)
        Dir.children(dir).select { |name| File.file?("#{dir}/#{name}/#{name}.#{ext}") }.sort
      end
    end
  end
end
