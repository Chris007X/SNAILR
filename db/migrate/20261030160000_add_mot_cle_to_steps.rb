# L'aperçu du parcours (30 octobre, premier test utilisateur) : un mot-clé de deux ou trois mots par étape,
# affiché dans la légende sous la spirale quand les étapes s'allument, pour voir le chemin avant de commencer
class AddMotCleToSteps < ActiveRecord::Migration[8.1]
  def change
    add_column :steps, :mot_cle, :string
  end
end
