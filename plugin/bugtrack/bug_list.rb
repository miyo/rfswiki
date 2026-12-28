# frozen_string_literal: true

require_relative 'bug_state'
require_relative '../../lib/posting'

module Plugin
  module Bugtrack
    # bugtrackプラグインで投稿されたバグの一覧を表示します。
    #
    # 第2引数にformを与えると状態変更用のフォームがあらわれます。
    #
    #   {{buglist プロジェクト名[,form]}}
    class BugList
      # 状態 => 背景色（一覧にはこの順に表示する）
      COLORS = {
        '提案'       => '#FFDDDD',
        '着手'       => '#FFFFDD',
        '完了'       => '#DDFFDD',
        'リリース済' => '#DDDDFF',
        '保留'       => '#DDDDDD',
        '却下'       => '#FFFFFF'
      }.freeze

      COLUMNS = %w[カテゴリ 優先度 状態 投稿者].freeze

      def paragraph(wiki, project = nil, form = nil)
        return Util.paragraph_error('プロジェクト名が指定されていません。') if project.to_s.empty?

        bugs    = load_bugs(wiki, project).group_by { |bug| bug['状態'] }
        counts  = COLORS.keys.map { |state| [state, bugs[state].to_a.size] }
        summary = [*counts, ['合計', counts.sum(&:last)]].map { |item| item.join('：') }.join(' / ')
        rows    = COLORS.flat_map do |state, color|
          bugs[state].to_a.map { |bug| row(wiki, bug, color, form == 'form') }
        end
        rows = ["  <tr><td colspan=\"6\" align=\"center\">バグレポートはありません</td></tr>\n"] if rows.empty?
        <<~HTML
          <p>#{summary}</p>
          <table border>
            <tr>
              <th><br></th>
              <th>カテゴリ</th>
              <th>優先度</th>
              <th>状態</th>
              <th>投稿者</th>
              <th>サマリ</th>
            </tr>
          #{rows.join}</table>
        HTML
      end

      private

      # 参照できるバグレポートの一覧（番号の大きい順）
      def load_bugs(wiki, project)
        pages = Posting.numbered_pages(wiki, "BugTrack-#{project}/", permit: 'show')
        pages.sort_by { |_, number| -number }.map do |page, number|
          source = wiki.get_page(page)
          bug    = COLUMNS.to_h { |name| [name, source[/^\*#{name}：[ \t]*(.*)$/, 1].to_s.strip] }
          bug.merge('ページ' => page, '番号' => number, 'サマリ' => source[/^!!!(.*)$/, 1].to_s)
        end
      end

      def row(wiki, bug, color, form)
        page  = bug['ページ']
        cells = [*COLUMNS, 'サマリ'].map { |name| "    <td>#{Util.escape_html(bug[name])}</td>\n" }
        html  = "  <tr bgcolor=\"#{color}\">\n" \
                "    <td><a href=\"#{wiki.create_page_url(page)}\">#{Util.escape_html(page)}</a></td>\n" \
                "#{cells.join}  </tr>\n"
        return html unless form

        "#{html}<tr bgcolor=\"#{color}\"><td colspan=\"6\">" \
          "#{BugState.form(wiki, page, "state#{bug['番号']}")}</td></tr>\n"
      end
    end
  end
end
