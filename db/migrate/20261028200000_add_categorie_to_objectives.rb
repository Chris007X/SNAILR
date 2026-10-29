class AddCategorieToObjectives < ActiveRecord::Migration[8.1]
  def change
    # Catégorie de l'objectif quand il vient de la liste recommandée (US22) ; sert à US15 et US17
    add_column :objectives, :categorie, :string
  end
end
