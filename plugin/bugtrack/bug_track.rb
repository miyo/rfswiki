# frozen_string_literal: true

require_relative 'bug_state'
require_relative '../../lib/posting'

module Plugin
  module Bugtrack
    # バグレポートを投稿するためのフォームを表示します。
    #
    # 引数としてプロジェクト名およびバグのカテゴリを指定します。
    #
    #   {{bugtrack プロジェクト名,カテゴリ１,カテゴリ２...}}
    #
    # このフォームからバグレポートを投稿すると
    #
    #   BugTrack-プロジェクト名/番号
    #
    # という名前のページが作成されます。
    # 登録済みのバグレポートの状態を変更する場合は、バグレポートを直接編集し、
    # 状態を「提案」「着手」「完了」「リリース済」「保留」「却下」のいずれかに
    # 書き換えてください。
    class BugTrack
      PRIORITIES = %w[緊急 重要 普通 低].freeze

      def paragraph(wiki, project = nil, *categories)
        return Util.paragraph_error('プロジェクト名が指定されていません。') if project.to_s.empty?
        return Util.paragraph_error('カテゴリが指定されていません。') if categories.empty?

        template = HTMLTemplate.new("#{wiki.config('tmpl_dir')}/bugtrack.tmpl")
        template.param('PRIORITY' => options(PRIORITIES),
                       'STATUS'   => options(BugState::STATES),
                       'CATEGORY' => options(categories),
                       'NAME'     => Posting.default_name(wiki))
        "<form action=\"#{wiki.create_url}\" method=\"post\">\n#{template.output}" \
          "<input type=\"hidden\" name=\"action\" value=\"BUG_POST\">\n" \
          "<input type=\"hidden\" name=\"project\" value=\"#{Util.escape_html(project)}\">\n" \
          "</form>\n"
      end

      private

      def options(values)
        values.map { |value| { 'NAME' => value, 'VALUE' => value } }
      end
    end
  end
end
