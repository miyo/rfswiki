# frozen_string_literal: true

require_relative 'util'

################################################################################
#
# テンプレートエンジン（Perlのモジュール HTML::Template 2.7 の互換実装）
#
# FSWikiで必要な次のタグに対応する。<TMPL_...> と <!--TMPL_...--> の
# どちらの形式でも記述できる。
#
#   TMPL_VAR NAME="x" [ESCAPE="HTML|URL|JS"] [DEFAULT="値"]
#   TMPL_IF NAME="x"     ～ [TMPL_ELSE] ～ /TMPL_IF
#   TMPL_UNLESS NAME="x" ～ [TMPL_ELSE] ～ /TMPL_UNLESS
#   TMPL_LOOP NAME="x"   ～ /TMPL_LOOP
#   TMPL_INCLUDE NAME="ファイル名"
#
# 使用例:
#   tmpl = HTMLTemplate.new('tmpl/header.tmpl')
#   tmpl.param('MENU' => [{ 'name' => 'トップ', 'href' => 'wiki.cgi' }])
#   html = tmpl.output
#
# HTML::Templateと同じく、LOOPの中から外側のパラメータは参照できない。
#
################################################################################
class HTMLTemplate
  class SyntaxError < StandardError; end

  MAX_INCLUDE_DEPTH = 10

  ATTRIBUTE = /(?:(\w+)\s*=\s*)?(?:"([^">]*)"|'([^'>]*)'|([^\s=>"']+?))(?=\s|-->|>|\z)/

  TAG = %r{
    <(?:!--\s*)?
    (/?TMPL_(?:VAR|LOOP|IF|ELSE|UNLESS|INCLUDE))   # $1: タグ名
    ((?:\s+#{ATTRIBUTE.source.gsub(/\((?!\?)/, '(?:')})*)   # $2: 属性
    \s*(?:--)?>
  }xi

  # TAGに一致しなかった、書き間違いと思われるタグ
  BROKEN_TAG = %r{<(?:!--\s*)?/?TMPL_}i

  JS_ESCAPES = { '\\' => '\\\\', "'" => "\\'", '"' => '\\"', "\n" => '\\n', "\r" => '\\r' }.freeze

  # 構文木のノード（地の文はStringのまま扱う）
  Var    = Struct.new(:name, :escape, :default)
  Cond   = Struct.new(:name, :negate, :body, :else_body)
  Repeat = Struct.new(:name, :body)

  # 閉じていないブロック（tag: 開始タグ名、node: ノード、nodes: 現在の追加先）
  Block = Struct.new(:tag, :node, :nodes, :line)

  # case_sensitiveにfalseを指定すると、パラメータ名の大文字と小文字を区別しない。
  def initialize(filename, case_sensitive: true)
    @case_sensitive = case_sensitive
    @params = {}
    @nodes  = parse_file(filename, 0)
  end

  # Hashを渡すとパラメータを設定し、名前を渡すと現在の値を返す。
  # テンプレートで使われていないパラメータは無視される。
  def param(arg)
    return @params[key(arg)] unless arg.is_a?(Hash)

    @params.merge!(normalize(arg))
    self
  end

  # パラメータを埋め込んだ結果を返す
  def output
    render(@nodes, @params, +'')
  end

  private

  def key(name)
    @case_sensitive ? name.to_s : name.to_s.downcase
  end

  def normalize(hash)
    hash.transform_keys { |name| key(name) }
  end

  #=============================================================================
  # 構文解析
  #=============================================================================

  def parse_file(filename, depth)
    raise SyntaxError, "#{filename}: TMPL_INCLUDEの入れ子が深すぎます。" if depth > MAX_INCLUDE_DEPTH

    # ファイルはEUC-JPとUTF-8のどちらでもよい
    parse(Util.to_utf8(File.binread(filename)), filename, depth)
  end

  def parse(source, filename, depth)
    root  = []
    stack = [Block.new(nil, nil, root, 1)]
    pos   = 0
    line  = 1

    while (match = TAG.match(source, pos))
      text = source[pos...match.begin(0)]
      add_text(stack.last.nodes, text, filename, line)
      line += text.count("\n")
      parse_tag(match[1].upcase, match[2], stack, filename, line, depth)
      line += match[0].count("\n")
      pos = match.end(0)
    end
    add_text(root_nodes(stack, filename), source[pos..], filename, line)
    root
  end

  def root_nodes(stack, filename)
    return stack.last.nodes if stack.size == 1

    syntax_error(filename, stack.last.line, "#{stack.last.tag}が閉じられていません。")
  end

  def add_text(nodes, text, filename, line)
    if (broken = BROKEN_TAG.match(text))
      syntax_error(filename, line + broken.pre_match.count("\n"), 'TMPLタグの書式が不正です。')
    end
    nodes << text unless text.empty?
  end

  def parse_tag(tag, attributes, stack, filename, line, depth)
    attributes = parse_attributes(attributes)
    name = attributes['NAME'].to_s
    fail_with = ->(message) { syntax_error(filename, line, message) }

    if %w[TMPL_VAR TMPL_IF TMPL_UNLESS TMPL_LOOP TMPL_INCLUDE].include?(tag) && name.empty?
      fail_with.("#{tag}にNAMEがありません。")
    end

    nodes = stack.last.nodes
    case tag
    when 'TMPL_VAR'
      nodes << Var.new(key(name), escape_type(attributes['ESCAPE'], fail_with), attributes['DEFAULT'])
    when 'TMPL_IF', 'TMPL_UNLESS'
      node = Cond.new(key(name), tag == 'TMPL_UNLESS', [], nil)
      nodes << node
      stack << Block.new(tag, node, node.body, line)
    when 'TMPL_LOOP'
      node = Repeat.new(key(name), [])
      nodes << node
      stack << Block.new(tag, node, node.body, line)
    when 'TMPL_ELSE'
      node = stack.last.node
      unless node.is_a?(Cond) && node.else_body.nil?
        fail_with.('対応するTMPL_IFまたはTMPL_UNLESSのないTMPL_ELSEです。')
      end
      stack.last.nodes = node.else_body = []
    when 'TMPL_INCLUDE'
      nodes.concat(parse_file(File.expand_path(name, File.dirname(filename)), depth + 1))
    else # 終了タグ
      fail_with.("対応する開始タグのない#{tag}です。") unless "/#{stack.last.tag}" == tag
      stack.pop
    end
  end

  def parse_attributes(source)
    source.scan(ATTRIBUTE).each_with_object({}) do |(name, *values), attributes|
      attributes[(name || 'NAME').upcase] = values.compact.first.to_s
    end
  end

  def escape_type(value, fail_with)
    case value.to_s.upcase
    when '', '0'     then nil
    when '1', 'HTML' then :html
    when 'URL'       then :url
    when 'JS'        then :js
    else fail_with.("ESCAPEの指定が不正です: #{value}")
    end
  end

  def syntax_error(filename, line, message)
    raise SyntaxError, "#{filename}:#{line}: #{message}"
  end

  #=============================================================================
  # 出力
  #=============================================================================

  def render(nodes, params, out)
    nodes.each do |node|
      case node
      when String then out << node
      when Var    then out << render_var(node, params)
      when Cond
        body = truthy?(params[node.name]) ^ node.negate ? node.body : node.else_body
        render(body, params, out) if body
      when Repeat then render_loop(node, params, out)
      end
    end
    out
  end

  def render_var(node, params)
    value = params[node.name]
    return node.default.to_s if value.nil?

    value = case value
            when true  then '1'
            when false then ''
            else Util.to_utf8(value)
            end
    escape(value, node.escape)
  end

  def render_loop(node, params, out)
    rows = params[node.name]
    return if rows.nil?
    raise ArgumentError, "TMPL_LOOPの#{node.name}には配列を指定してください。" unless rows.is_a?(Array)

    rows.each { |row| render(node.body, normalize(row), out) }
  end

  # Perlと同じ真偽判定（空文字列、0、"0"、空の配列も偽）
  def truthy?(value)
    case value
    when nil, false, '', '0', 0 then false
    when Array then !value.empty?
    else true
    end
  end

  def escape(value, type)
    case type
    when :html then Util.escape_html(value).gsub("'", '&#39;')
    when :js   then value.gsub(/[\\'"\n\r]/, JS_ESCAPES)
    when :url
      Util.to_euc(value).gsub(/[^a-zA-Z0-9_.\-]/n) { |byte| format('%%%02X', byte.ord) }
          .force_encoding(Encoding::UTF_8)
    else value
    end
  end
end
