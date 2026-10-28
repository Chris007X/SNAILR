class AddRelanceToUsers < ActiveRecord::Migration[8.1]
  def change
    # Relance au moment choisi (US07) : jour, heure, actif, jeton des liens en un geste,
    # et la dernière relance envoyée (une par semaine au plus, jamais deux sur la même étape sans action).
    add_column :users, :relance_jour, :integer
    add_column :users, :relance_heure, :integer
    add_column :users, :relance_active, :boolean, null: false, default: false
    add_column :users, :relance_token, :string
    add_column :users, :last_relance_at, :datetime
    add_column :users, :last_relance_step_id, :bigint
    add_index :users, :relance_token, unique: true
  end
end
