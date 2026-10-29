class AddPartageToObjectives < ActiveRecord::Migration[8.1]
  def change
    # « Partager mon objectif, anonymement » (US15) : seul l'intitulé est montré aux autres, jamais pour un mineur
    add_column :objectives, :partage, :boolean, null: false, default: false
    add_index :objectives, :partage
  end
end
