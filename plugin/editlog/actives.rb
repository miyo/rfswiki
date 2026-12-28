# frozen_string_literal: true

require_relative 'edit_log'

module Plugin
  module Editlog
    # アクティブなユーザを一覧表示します。
    #
    # 引数で表示件数を指定できます。(0で全員表示)
    #
    #   {{actives 5}}
    #
    # n日前までの統計をとることもできます。省略すると30日前までになります。
    #
    #   {{actives 5,7}}
    class Actives
      def paragraph(wiki, max = nil, days = nil)
        days   = days.to_i.positive? ? days.to_i : 30
        oldest = Time.now.to_i - days * 24 * 3600
        counts = EditLog.entries(wiki).select { |entry| entry.epoch > oldest }.map(&:id).tally
        return '更新履歴はありません。' if counts.empty?

        users = counts.sort_by { |id, count| [-count, id] }
        users = users.first(max.to_i) if max.to_i.positive?
        users.map { |id, count| "*#{id.empty? ? '未ログイン' : id}(#{count})\n" }.join
      end
    end
  end
end
