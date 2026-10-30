# Le mode nuit (30 octobre) : « nuit » (fond noir mat, texte blanc), choisi dans Compte ; vide ou « clair » : thème clair, par défaut
class AddThemeUiToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :theme_ui, :string
  end
end
