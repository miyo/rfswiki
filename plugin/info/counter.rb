# frozen_string_literal: true

module Plugin
  module Info
    # アクセス数を表示します。
    #
    #   {{counter カウンタ名}}
    #
    # カウンタ名は省略できます。
    class Counter
      def inline(wiki, name = nil)
        name = 'default' if name.to_s.empty?
        file = "#{wiki.config('log_dir')}/count-#{Util.url_encode(name)}.txt"
        Util.with_lock(file) do
          count = (File.exist?(file) ? File.read(file).to_i : 0) + 1
          File.write("#{file}.tmp", count.to_s)
          File.rename("#{file}.tmp", file)
          count.to_s
        end
      end
    end
  end
end
