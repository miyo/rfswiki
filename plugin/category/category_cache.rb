# frozen_string_literal: true

module Plugin
  module Category
    # カテゴリごとのページの一覧を記録したキャッシュ（category.cache）
    #
    # ファイルの内容は { カテゴリ名 => "タブ区切りのページ名" } の形式。
    # ページの保存時と削除時に、フックとして更新する。
    class CategoryCache
      # { カテゴリ名 => [ページ名, ...] } を返す。ファイルがなければ作成する。
      def self.load(wiki)
        file = cache_file(wiki)
        create(wiki) unless File.exist?(file)
        Util.load_config_hash(nil, file).transform_values { |value| value.split("\t").reject(&:empty?) }
      end

      def self.create(wiki)
        cache = {}
        wiki.get_page_list.each { |page| add_page(wiki, cache, page) }
        Util.save_config_hash(nil, cache_file(wiki), cache.transform_values { |pages| pages.join("\t") })
      end

      def self.update(wiki, page)
        return create(wiki) unless File.exist?(cache_file(wiki))

        Util.sync_update_config(nil, cache_file(wiki)) do |hash|
          cache = hash.transform_values { |value| value.split("\t").reject { |name| [page, ''].include?(name) } }
          add_page(wiki, cache, page)
          cache.reject { |_, pages| pages.empty? }.transform_values { |pages| pages.join("\t") }
        end
      end

      def self.cache_file(wiki)
        "#{wiki.config('log_dir')}/category.cache"
      end
      private_class_method :cache_file

      def self.add_page(wiki, cache, page)
        return if page.start_with?('Template/')

        categories(wiki, wiki.get_page(page)).each { |name| (cache[name] ||= []) << page }
      end
      private_class_method :add_page

      # ページのソースに書かれているカテゴリ
      def self.categories(wiki, source)
        lines = source.split("\n").reject { |line| line.start_with?(' ', "\t", '//') }
        lines.flat_map do |line|
          line.scan(/\{\{(category\s+.+?\s*\}\})/).flat_map do |(text)|
            names = wiki.parse_inline_plugin(text)&.args.to_a
            names.size > 1 && names.last == 'nolink' ? names[0..-2] : names
          end
        end.reject(&:empty?).uniq
      end
      private_class_method :categories

      def hook(wiki, _name)
        self.class.update(wiki, wiki.get_cgi.param('page'))
      end
    end
  end
end
