class CreateEvents < ActiveRecord::Migration[8.1]
  def change
    # Plan de marquage (partie 12.3 du dossier) : une table maison, aucun outil tiers.
    create_table :events do |t|
      t.references :user, null: false, foreign_key: true
      t.string :name, null: false
      t.jsonb :properties, null: false, default: {}
      t.datetime :created_at, null: false
    end

    add_index :events, [:name, :created_at]
  end
end
