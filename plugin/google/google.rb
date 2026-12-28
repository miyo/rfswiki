# frozen_string_literal: true

module Plugin
  module Google
    # Googleの検索ボックスを表示します。
    #
    #   {{google}}
    #
    # サイト検索機能を持たせることもできます。
    #
    #   {{google サーバ名}}
    #
    # 日本語のページから検索させるための選択を表示することができます。
    #
    #   {{google l}}
    #
    # Menu向けにテキストボックスとボタンを縦に配置できます。
    #
    #   {{google v}}
    #
    # 検索結果を新しい窓で開くように出来ます。
    #
    #   {{google t}}
    #
    # テキストボックスの幅が指定できます。
    #
    #   {{google s幅}}
    #
    # 幅は1～255の間で指定してください。
    #
    # 表示位置の指定が出来ます。
    #
    #   {{google (center|right|left)}}
    #
    # これらのオプションは併用することもできます。
    # カンマで区切って記述してください。順序は任意です。
    #
    #   {{google サーバ名,l,v,t,s幅,center}}
    class Google
      # 以前のロゴの指定（25whtなど）。現在は使われないので無視する。
      LOGO = /\A[2456][05](?:wht|gry|blk)\z/i

      def paragraph(wiki, *args)
        options = { size: 31, align: 'center' }
        args.map { |arg| Util.trim(arg) }.each do |arg|
          error = parse_option(options, arg)
          return Util.paragraph_error(error) if error
        end
        options[:vertical] ? vertical(options) : horizontal(options)
      end

      private

      # オプションを解析してoptionsに設定する。不正な場合はエラーメッセージを返す。
      def parse_option(options, arg)
        case arg
        when LOGO    then nil
        when /\Av\z/i then options[:vertical] = true
        when /\Al\z/i then options[:lang] = true
        when /\At\z/i then options[:target] = ' target="_blank"'
        when /\As([0-9]+)\z/
          return 'サイズは1～255で指定してください。' unless $1.to_i.between?(1, 255)

          options[:size] = $1.to_i
        when 'center', 'right', 'left' then options[:align] = arg
        when /\A[-0-9A-Za-z.]+\z/
          return 'ドメインが複数指定されています。' if options[:domain]

          options[:domain] = arg
        else
          return 'ドメイン名に使用できない文字があります。'
        end
        nil
      end

      def vertical(options)
        html = +''
        html << site_option(options[:domain], 'WWW', options[:domain]) if options[:domain]
        html << lang_option('ウェブ全体', '日本語') if options[:lang]
        form(options, <<~HTML)
          #{text_box(options)}#{small(html)}<br>
          <input type="submit" name="btnG" value="Google検索">
        HTML
      end

      def horizontal(options)
        html = +''
        html << site_option(options[:domain], ' WWW を検索', " #{options[:domain]} を検索") if options[:domain]
        html << lang_option('ウェブ全体から検索', '日本語のページを検索') if options[:lang]
        form(options, <<~HTML)
          <table style="border: none"><tr><td style="border: none" align=center>
          #{text_box(options)}
          <input type="submit" name="btnG" value="Google検索">#{small(html)}
          </td></tr></table>
        HTML
      end

      def form(options, content)
        <<~HTML
          <!-- Google  -->
          <div class="plugin_google" align="#{options[:align]}">
            <form method="GET" action="https://www.google.co.jp/search"#{options[:target]}>
          #{content}<input type="hidden" name="hl" value="ja">
          <input type="hidden" name="ie" value="EUC-JP">
            </form>
          </div>
          <!-- /Google -->
        HTML
      end

      def text_box(options)
        "<input type=\"text\" name=\"q\" size=\"#{options[:size]}\" maxlength=\"255\" value=\"\" " \
          'placeholder="Google検索">'
      end

      def site_option(domain, all_label, site_label)
        "<input type=hidden name=domains value=\"#{domain}\"><br>" \
          "<input type=radio name=sitesearch value=\"\">#{all_label} " \
          "<input type=radio name=sitesearch value=\"#{domain}\" checked>#{site_label}\n"
      end

      def lang_option(all_label, japanese_label)
        "<br><input type=radio name=lr value=\"\" checked>#{all_label} " \
          "<input type=radio name=lr value=lang_ja >#{japanese_label}\n"
      end

      def small(html)
        html.empty? ? '' : "<font size=-1>#{html}</font>"
      end
    end
  end
end
