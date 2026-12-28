# frozen_string_literal: true

require_relative 'yuki_wiki_format'

module Plugin
  module Format
    # WalWikiの書式をサポートするフォーマットプラグイン
    #
    # 行頭の記号と文字の装飾はYukiWikiと同じで、リンクの書式だけが異なる。
    class WalWikiFormat < YukiWikiFormat
      URL = %r{(?:\w+://|mailto:)}

      TO_INLINE = [
        *YukiWikiFormat::TO_INLINE,
        [/\[\[[^ ]+?\]\]/, ->(match) { match[0] }],
        [/\[\[([^\[]+?) (#{URL}[^ ]+?)\]\]/, ->(match) { "[#{match[1]}|#{match[2]}]" }],
        [/\[\[(.+?) ([^ ]+?)\]\]/, ->(match) { "[[#{match[1]}|#{match[2]}]]" }]
      ].freeze

      FROM_INLINE = [
        *YukiWikiFormat::FROM_INLINE,
        [/\[([^\[]+?)\|(#{URL}[^\]]+?)\]/, ->(match) { "[[#{match[1]} #{match[2]}]]" }],
        [/\[\[([^|]+?)\|([^|]+?)\]\]/, ->(match) { "[[#{match[1]} #{match[2]}]]" }]
      ].freeze
    end
  end
end
