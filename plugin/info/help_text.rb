# frozen_string_literal: true

module Plugin
  module Info
    # プラグインのソースに書かれている説明を取り出す関数
    #
    # 説明は、プラグインのクラスの直前に書かれているコメント。次の書式を使える。
    #
    # - 空行で区切ったものは、別々の段落になる
    # - 空白2つ以上で字下げした行は、整形済みテキストになる
    # - 「- 」で始まる行は、箇条書きになる
    module HelpText
      module_function

      # 説明の1行目（プラグインがなければ空文字列）
      def summary(wiki, name)
        lines(wiki, name).to_a.first.to_s
      end

      # 説明のHTML（プラグインがなければnil）
      def html(wiki, name)
        lines(wiki, name)&.chunk { |line| type(line) }&.map do |type, group|
          case type
          when :pre  then "<pre>#{group.map { |line| "#{Util.escape_html(line[2..])}\n" }.join}</pre>\n"
          when :list then "<ul>\n#{group.map { |line| "<li>#{Util.escape_html(line[2..])}</li>\n" }.join}</ul>\n"
          when :text then "<p>#{group.map { |line| Util.escape_html(line) }.join("\n")}</p>\n"
          end
        end&.join
      end

      def type(line)
        case line
        when ''      then :blank
        when /\A  /  then :pre
        when /\A- /  then :list
        else :text
        end
      end
      private_class_method :type

      # クラスの直前に書かれているコメントの各行
      def lines(wiki, name)
        # ファイル名は登録されているプラグインから求める（リクエストの値を使わない）
        class_name = wiki.get_plugin_info(name)&.fetch('class')
        return if class_name.nil?

        file   = File.expand_path(Util.get_module_file(class_name), wiki.config('plugin_dir'))
        source = File.readlines(file, encoding: 'UTF-8', chomp: true)
        index  = source.index { |line| line.match?(/\A\s*class #{class_name.split('::').last}\b/) } || 0
        source.first(index).reverse.take_while { |line| line.match?(/\A\s*#/) }
              .reverse.map { |line| line.sub(/\A\s*# ?/, '') }
      end
      private_class_method :lines
    end
  end
end
