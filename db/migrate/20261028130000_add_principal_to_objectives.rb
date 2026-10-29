class AddPrincipalToObjectives < ActiveRecord::Migration[8.1]
  def change
    # Un seul objectif principal par personne (F23) : la colonne existe dès vendredi,
    # la spirale s'ouvre dessus au retour (US05, Q1).
    add_column :objectives, :principal, :boolean, default: false, null: false
    add_index :objectives, :user_id, unique: true, where: "principal", name: "index_objectives_on_user_id_principal"
  end
end
