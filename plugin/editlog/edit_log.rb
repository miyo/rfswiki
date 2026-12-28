# frozen_string_literal: true

module Plugin
  module Editlog
    # ページの保存と削除を記録するフックプラグイン
    #
    # ログの1行は「日付 時刻 エポック秒 操作 ページ名 ユーザID」の形式。
    # ページ名はURLエンコードし、ログインしていない場合のユーザIDは空になる。
    class EditLog
      Entry = Struct.new(:date, :time, :epoch, :action, :page, :id)

      def self.file(wiki)
        "#{wiki.config('log_dir')}/useredit.log"
      end

      # 記録の一覧（古い順）
      def self.entries(wiki)
        return [] unless File.exist?(file(wiki))

        File.foreach(file(wiki), mode: 'rb').map do |line|
          date, time, epoch, action, page, id = line.split(' ').map { |value| Util.from_euc(value) }
          Entry.new(date, time, epoch.to_i, action, page, id.to_s)
        end
      end

      def hook(wiki, _name)
        page   = wiki.get_cgi.param('page')
        now    = wiki.get_last_modified(page) || Time.now.to_i
        action = if wiki.get_cgi.param('content').to_s.empty? then 'delete'
                 elsif wiki.get_backup(page).to_s.empty? then 'create'
                 else 'modify'
                 end
        line = [Time.at(now).strftime('%Y/%m/%d %H:%M:%S'), now, action, Util.url_encode(page),
                wiki.get_login_info&.fetch('id')].join(' ')
        file = self.class.file(wiki)
        Util.with_lock(file) { File.binwrite(file, "#{line}\n", mode: 'a') }
      end
    end
  end
end
