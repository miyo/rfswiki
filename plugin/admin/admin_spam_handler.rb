# frozen_string_literal: true

module Plugin
  module Admin
    # スパム対策の設定を行うアクションハンドラ
    class AdminSpamHandler
      RULES = %w[RULE_MULTI_URL RULE_NO_USERAGENT].freeze

      def do_action(wiki)
        wiki.set_title('スパム対策の設定')
        wiki.get_cgi.submitted?('SAVE') ? save(wiki) : form(wiki)
      end

      private

      def save(wiki)
        cgi = wiki.get_cgi
        Util.save_config_text(wiki, 'spam.dat', cgi.param('spam').to_s)
        Util.save_config_text(wiki, 'spam_ip.dat', cgi.param('spam_ip').to_s)
        Util.save_config_text(wiki, 'spam_rules.dat', (RULES & cgi.params('rules')).join("\n"))
        wiki.redirect_url(wiki.create_url('action' => 'ADMINSPAM'))
      end

      def form(wiki)
        template = HTMLTemplate.new("#{wiki.config('tmpl_dir')}/admin_spam.tmpl")
        template.param('SPAM_CONTENT' => Util.load_config_text(wiki, 'spam.dat'),
                       'SPAM_IP'      => Util.load_config_text(wiki, 'spam_ip.dat'))
        enabled = Util.load_config_text(wiki, 'spam_rules.dat').split("\n")
        RULES.each { |rule| template.param(rule => enabled.include?(rule)) }
        <<~HTML
          <form action="#{wiki.create_url}" method="POST">
          #{template.output}<input type="hidden" name="action" value="ADMINSPAM">
          </form>
        HTML
      end
    end
  end
end
