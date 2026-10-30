# Le soutien d'une marque, fermé d'une petite croix au-dessus de la spirale (30 octobre) : il ne revient plus sur ce défi
class AddSoutienFermeToObjectives < ActiveRecord::Migration[8.1]
  def change
    add_column :objectives, :soutien_ferme, :boolean, default: false, null: false
  end
end
