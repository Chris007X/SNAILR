# L'ordre des défis dans Mes défis (29 octobre), choisi par appui long et glisser ; vide tant que la personne n'a rien déplacé
class AddRangToObjectives < ActiveRecord::Migration[8.1]
  def change
    add_column :objectives, :rang, :integer
  end
end
