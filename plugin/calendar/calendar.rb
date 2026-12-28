# frozen_string_literal: true

require_relative 'month_table'

module Plugin
  module Calendar
    # カレンダを表示します。
    #
    #   {{calendar カレンダ名}}
    #
    # カレンダの「<<」をクリックすると前月、
    # 「>>」をクリックすると翌月、
    # 年月をクリックするとその月のカレンダとページ内容を一覧表示します。
    # また、カレンダの日付をクリックすると該当する日付のページを表示
    # （ページが存在しない場合は編集画面を表示）します。
    #
    # オプションで編集画面に見本として表示されるテンプレートページを指定することができます。
    #
    #   {{calendar カレンダ名[,テンプレートとなるページ名[,表示月指定]]}}
    #
    # 表示月指定に [半角10進数]next と書くと、[半角10進数]月後のカレンダーを表示します。
    # 表示月指定に [半角10進数]prev と書くと、[半角10進数]月前のカレンダーを表示します。
    # 表示月指定に [半角で1～12] と書くと、[1～12]月のカレンダーを表示します。
    # その他の表示月指定は無視されます。
    #
    # 以下にカレンダプラグインの使用例を示します。
    #
    #   {{calendar 予定表}}
    #   {{calendar 予定表,予定表テンプレート}}
    #   {{calendar 予定表,予定表テンプレート,6}} : 6月のカレンダー
    #   {{calendar 予定表, ,1next}} : 翌月のカレンダー
    #   {{calendar 予定表, ,2prev}} : 先々月のカレンダー
    #
    # CSSで表示形式を変更することも出来ます。使用しているクラス名は以下の通りです。
    #
    # - today … 今日の日付
    # - have … 予定や日記のある日付
    # - calendar-prev-month、calendar-current-month、calendar-next-month … ナビゲーションバー
    # - calendar-sunday、calendar-weekday、calendar-saturday … 曜日
    # - calendar-day … 日付のセル
    # - calendar … カレンダーのtable部分
    # - plugin-calendar … calendarプラグインの出力全体
    #
    # 使用しているid名は以下の通りです。
    #
    # - calendar-[半角で1～12] … [1～12]月が指定された時
    # - calendar-[半角10進数]next … [半角10進数]月後を指定した時
    # - calendar-[半角10進数]prev … [半角10進数]月前を指定した時
    class Calendar
      MAX_STEP = 12_000 # 日付の計算ができる範囲に制限する

      def paragraph(wiki, name = nil, template = nil, month = nil)
        return Util.paragraph_error('カレンダ名が指定されていません。') if name.to_s.empty?

        template = nil unless wiki.page_exists(template)
        first, id = parse_month(month.to_s)
        MonthTable.new(wiki, name, template).html(first, id)
      end

      private

      # 表示月の指定を [その月の1日, HTMLのid] に変換する
      def parse_month(text)
        today = Date.today
        first = Date.new(today.year, today.month, 1)
        case text
        when /(\d*)(next|prev)/i
          step = $1.to_i.clamp(1, MAX_STEP)
          type = $2.downcase
          [type == 'next' ? first >> step : first << step, "calendar-#{step}#{type}"]
        when /(\d+)/
          month = $1.to_i
          return [first, nil] unless month.between?(1, 12)

          # 今月に最も近い年の月を表示する
          year = today.year
          year -= 1 if month - today.month > 6
          year += 1 if month - today.month < -6
          [Date.new(year, month, 1), "calendar-#{month}"]
        else
          [first, nil]
        end
      end
    end
  end
end
