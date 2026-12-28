# frozen_string_literal: true

require_relative 'vote'

module Plugin
  module Vote
    # 投票を集計するアクションハンドラ
    class VoteHandler
      def do_action(wiki)
        cgi = wiki.get_cgi
        if cgi.submitted?('vote') && cgi.submitted?('item')
          Util.sync_update_config(nil, Vote.file(wiki, cgi.param('vote'))) do |counts|
            item = cgi.param('item')
            counts.merge(item => counts[item].to_i + 1)
          end
        end
        wiki.redirect(cgi.param('page'))
      end
    end
  end
end
