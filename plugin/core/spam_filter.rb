# frozen_string_literal: true

module Plugin
  module Core
    # スパムの投稿を拒否するフックプラグイン
    #
    # 拒否した場合は保存せずに元のページを表示する。管理者の投稿は検査しない。
    class SpamFilter
      MAX_URLS_PER_LINE = 4

      def hook(wiki, _name)
        login = wiki.get_login_info
        return if login && login['type'].to_i.zero?

        content = wiki.get_cgi.param('content').to_s
        return if content.empty?

        wiki.redirect(wiki.get_cgi.param('page')) if spam?(wiki, content)
      end

      private

      def spam?(wiki, content)
        rules = load_lines(wiki, 'spam_rules.dat')
        return true if rules.include?('RULE_MULTI_URL') && many_urls?(content)
        return true if rules.include?('RULE_NO_USERAGENT') && ENV['HTTP_USER_AGENT'].to_s.empty?
        return true if load_lines(wiki, 'spam.dat').any? { |word| content.include?(word) }

        load_lines(wiki, 'spam_ip.dat').any? { |range| in_range?(ENV['REMOTE_ADDR'].to_s, range) }
      end

      def load_lines(wiki, file)
        Util.load_config_text(wiki, file).split("\n").reject { |line| line.strip.empty? }
      end

      def many_urls?(content)
        content.split("\n").any? { |line| line.scan('http:').size > MAX_URLS_PER_LINE }
      end

      # IPv4アドレスの各部分が「開始-終了」（または単独のアドレス）の範囲に含まれるか
      def in_range?(client, range)
        from, to = range.split('-').map { |address| address.strip.split('.').map(&:to_i) }
        to ||= from
        parts = client.split('.').map(&:to_i)
        return false unless [parts, from, to].all? { |address| address&.size == 4 }

        parts.each_with_index.all? { |part, index| part.between?(from[index], to[index]) }
      end
    end
  end
end
