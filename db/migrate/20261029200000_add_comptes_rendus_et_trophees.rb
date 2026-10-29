# Le compte rendu de chaque étape (29 octobre) : un lien relu, le mot de l'app, une piste ;
# et le défi terminé : son trophée, son bilan « Votre parcours », sa date.
class AddComptesRendusEtTrophees < ActiveRecord::Migration[8.1]
  def change
    add_column :reponses, :lien, :string
    add_column :reponses, :lien_titre, :string
    add_column :reponses, :lien_duree, :integer
    add_column :reponses, :mot, :text
    add_column :reponses, :piste, :text
    add_column :reponses, :relue, :boolean, default: true, null: false

    add_column :objectives, :trophee, :string
    add_column :objectives, :bilan, :text
    add_column :objectives, :termine_at, :datetime
  end
end
