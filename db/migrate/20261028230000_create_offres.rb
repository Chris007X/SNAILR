class CreateOffres < ActiveRecord::Migration[8.1]
  def change
    # Catalogue d'offres fourni par les partenaires (US17, après décembre). Vide tant qu'aucun partenaire n'est signé.
    # Rien n'est inventé : chaque ligne est écrite par le partenaire. Mentions légales des jeux-concours à vérifier avant mise en ligne.
    create_table :offres do |t|
      t.string :partenaire, null: false
      t.string :intitule, null: false
      t.string :categorie                      # nil : toutes les catégories
      t.integer :seuil_points, null: false, default: 0
      t.date :debut
      t.date :fin
      t.text :texte, null: false               # le texte de l'offre, fourni par le partenaire
      t.timestamps
    end
    add_index :offres, [:categorie, :seuil_points]

    # Accord explicite pour recevoir des offres (jamais pour une personne mineure)
    add_column :users, :offres_ok, :boolean, null: false, default: false
  end
end
