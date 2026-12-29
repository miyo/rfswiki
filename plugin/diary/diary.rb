# frozen_string_literal: true

require_relative 'month_table'

module Plugin
  module Diary
    # 日記のカレンダを表示します。
    #
    #   {{diary 日記名}}
    #
    # calendarプラグインと似ていますが、以下のような特徴があります。
    #
    # - 日記の先頭の見出しをタイトルとみなし、カレンダに表示します
    # - 日記を10件ずつの一覧で表示できます
    # - 日付を選択して、日記を書いたり表示したりできます
    # - 祝日を表示できます
    #
    # カレンダの「前の月<<」「>>次の月」をクリックすると前月、翌月、
    # 年月をクリックするとその月のカレンダと日記の内容を一覧表示します。
    # 「リスト」をクリックすると日記の一覧を表示します。
    #
    # カレンダの下で日付を選択すると、その日の日記を表示します。
    # 管理者でログインしている場合は「追加」ボタンになり、日記がなければ編集画面を表示します。
    # ログインしていない場合、日に「x」を選択すると、その月の日記を一覧表示します。
    #
    # オプションで祝日ページを指定することができます。
    #
    #   {{diary 日記名,祝日ページ名}}
    #
    # 祝日ページには、以下のように「月-日」または「年-月-日」の形式で祝日を書いておきます。
    # 振替休日は自動的に表示されます。
    #
    #   *1-1 元旦
    #   *2004-1-12 成人の日
    #
    # CSSで表示形式を変更することも出来ます。使用しているクラス名は以下の通りです。
    #
    # - plugin-diary … diaryプラグインの出力全体
    # - diary-calendar … カレンダのtable部分
    # - navi … ナビゲーションバー
    # - week … 曜日
    # - today … 今日の日付
    # - have … 日記のある日付
    # - sunday、saturday、holiday … 日曜日、土曜日、祝日の日付
    # - diary-calendar-bottom … カレンダの下の日付を選択する部分
    #
    # 日付のセルにタイトルや祝日名を表示するので、セルの大きさを指定しておくと見やすくなります。
    #
    #   .diary-calendar td { width: 80px; height: 50px; font-size: 80%; text-align: center; }
    #   .diary-calendar-bottom { text-align: center; }
    #   td.sunday { background-color: #FF9999; }
    #   td.saturday { background-color: #9999FF; }
    #   td.holiday { color: red; }
    class Diary
      def paragraph(wiki, name = nil, holiday = nil)
        return Util.paragraph_error('日記名が指定されていません。') if name.to_s.empty?

        today = Date.today
        MonthTable.new(wiki, name, holiday).html(Date.new(today.year, today.month, 1))
      end
    end
  end
end
