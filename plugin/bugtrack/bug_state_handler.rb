# frozen_string_literal: true

require_relative 'bug_state'
require_relative '../../lib/posting'

module Plugin
  module Bugtrack
    # バグレポートの状態を変更するアクションハンドラ
    class BugStateHandler
      def do_action(wiki)
        cgi    = wiki.get_cgi
        source = cgi.param('source').to_s
        state  = cgi.param('state').to_s
        page   = cgi.param('page')

        if cgi.submitted?('source') && wiki.page_exists(source) && BugState::STATES.include?(state)
          return wiki.error(403, 'ページの編集は許可されていません。') unless wiki.can_modify_page(source)

          Posting.update_page(wiki, source) do |content|
            content.sub(/^(\*状態：)[ \t]*.*$/) { "#{$1} #{state}" }
          end
        end
        wiki.redirect(page)
      end
    end
  end
end
