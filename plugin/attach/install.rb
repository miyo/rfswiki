# frozen_string_literal: true

module Plugin
  module Attach
    # Wikiページにファイルを添付するためのプラグインを提供します。
    class Install
      def self.install(wiki)
        wiki.add_hook('initialize',  'Plugin::Attach::AttachInitializer')
        wiki.add_hook('remove_wiki', 'Plugin::Attach::AttachInitializer')
        wiki.add_hook('rename',      'Plugin::Attach::AttachRename')
        wiki.add_handler('ATTACH', 'Plugin::Attach::AttachHandler')

        wiki.add_inline_plugin('ref', 'Plugin::Attach::Ref', 'HTML')
        wiki.add_paragraph_plugin('ref_image', 'Plugin::Attach::RefImage', 'WIKI')
        wiki.add_paragraph_plugin('ref_text',  'Plugin::Attach::RefText',  'WIKI')
        wiki.add_paragraph_plugin('files',     'Plugin::Attach::Files',    'HTML')
        wiki.add_paragraph_plugin('attach',    'Plugin::Attach::Attach',   'HTML')
        wiki.add_editform_plugin('Plugin::Attach::AttachForm', 50)

        wiki.add_admin_menu('MIMEタイプ', wiki.create_url('action' => 'ADMINMIME'), 990,
                            'MIMEタイプの追加、削除を行います。')
        wiki.add_admin_handler('ADMINMIME', 'Plugin::Attach::AdminMIMEHandler')
      end
    end
  end
end
