# frozen_string_literal: true

require_relative 'diff'

module Plugin
  module Core
    # ページの保存時と削除時に、管理者にメールを送信するフックプラグイン
    class SendMail
      def hook(wiki, _name)
        return if wiki.config('admin_mail').to_s.empty?
        return if wiki.config('send_mail').to_s.empty? && wiki.config('smtp_server').to_s.empty?

        page    = wiki.get_cgi.param('page')
        content = wiki.get_cgi.param('content').to_s
        backup  = wiki.get_backup(page)
        action  = if content.empty? then '削除'
                  elsif backup.empty? then '作成'
                  else '更新'
                  end
        Util.send_mail(wiki, "#{wiki.config('mail_prefix')}#{page}が#{action}されました",
                       body(wiki, page, content, backup))
      end

      private

      def body(wiki, page, content, backup)
        login = wiki.get_login_info
        mail  = +''
        mail << "ID:#{login['id']}\n" if enabled?(wiki, 'mail_id') && login
        mail << "IP:#{ENV['REMOTE_ADDR']}\n" if enabled?(wiki, 'mail_remote_addr')
        mail << "UA:#{Util.to_utf8(ENV['HTTP_USER_AGENT'])}\n" if enabled?(wiki, 'mail_user_agent')
        mail << section('変更の差分', Diff.diff_text(wiki, page)) if enabled?(wiki, 'mail_diff')
        mail << section('変更前のソース', backup) if enabled?(wiki, 'mail_backup_source')
        mail << section('変更後のソース', content) if enabled?(wiki, 'mail_modified_source')
        mail
      end

      def enabled?(wiki, name)
        wiki.config(name).to_i == 1
      end

      def section(title, text)
        "----\n以下は#{title}です。\n----\n#{text}\n"
      end
    end
  end
end
