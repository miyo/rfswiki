# frozen_string_literal: true

require_relative 'bug_track'

module Plugin
  module Bugtrack
    # バグレポートのページを作成するアクションハンドラ
    class BugTrackHandler
      def do_action(wiki)
        project = wiki.get_cgi.param('project').to_s
        values  = %w[name subject category priority status].to_h { |key| [key, Posting.line_param(wiki, key)] }
        error   = input_error(wiki, project, values)
        return wiki.error(400, error) if error

        Posting.remember_name(wiki, values['name'])
        page = Posting.create_numbered_page(wiki, "BugTrack-#{project}/") { source(wiki, values) }
        wiki.redirect(page)
      end

      private

      def input_error(wiki, project, values)
        return '名前が入力されていません。' if values['name'].empty?
        return 'サマリが入力されていません。' if values['subject'].empty?
        return 'バグ内容が入力されていません。' unless wiki.get_cgi.submitted?('content')

        valid = !project.empty? && Util.check_pagename("BugTrack-#{project}/1") &&
                BugTrack::PRIORITIES.include?(values['priority']) && BugState::STATES.include?(values['status'])
        'パラメータが不正です。' unless valid
      end

      def source(wiki, values)
        content = Posting.to_fswiki(wiki, wiki.get_cgi.param('content').gsub(/\r\n?/, "\n"), inline: false)
        text    = values.transform_values { |value| Posting.to_fswiki(wiki, value) }
        <<~WIKI
          !!!#{text['subject']}
          *投稿者： #{text['name']}
          *カテゴリ： #{text['category']}
          *優先度： #{text['priority']}
          *状態： #{text['status']}
          *日時： #{Util.format_date(Time.now)}
          {{bugstate}}
          !!内容
          #{content}
          !!コメント
          {{comment}}
        WIKI
      end
    end
  end
end
