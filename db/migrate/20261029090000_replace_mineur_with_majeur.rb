class ReplaceMineurWithMajeur < ActiveRecord::Migration[8.1]
  # La case du Compte certifie « J'ai 18 ans ou plus », comme sur la plupart des sites (demande du 29 octobre).
  # Sans cette certification, la personne est traitée comme mineure : version A, pas de partage, pas d'offres.
  def up
    add_column :users, :majeur, :boolean, null: false, default: false
    execute "UPDATE users SET majeur = NOT mineur"
    remove_column :users, :mineur
  end

  def down
    add_column :users, :mineur, :boolean, null: false, default: false
    execute "UPDATE users SET mineur = NOT majeur"
    remove_column :users, :majeur
  end
end
