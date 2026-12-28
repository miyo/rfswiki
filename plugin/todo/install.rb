# frozen_string_literal: true

module Plugin
  module Todo
    # Wikiページ上でTODOの管理を行うためのプラグインを提供します。
    class Install
      def self.install(wiki)
        wiki.add_paragraph_plugin('todolist', 'Plugin::Todo::ToDoList', 'HTML')
        wiki.add_handler('FINISH_TODO', 'Plugin::Todo::ToDoHandler')
        wiki.add_paragraph_plugin('todoadd', 'Plugin::Todo::ToDoAdd', 'HTML')
        wiki.add_handler('ADD_TODO', 'Plugin::Todo::ToDoAddHandler')
      end
    end
  end
end
