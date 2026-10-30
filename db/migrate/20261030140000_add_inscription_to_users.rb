# L'inscription (30 octobre) : le visiteur anonyme devient un compte, sans perdre son chemin. On garde quand et d'où
# il s'est inscrit, et son accord, daté, pour recevoir des nouvelles par e-mail (marketing, jamais sans accord).
class AddInscriptionToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :inscrit_at, :datetime
    add_column :users, :source_inscription, :string
    add_column :users, :nouvelles_ok, :boolean, default: false, null: false
    add_column :users, :nouvelles_ok_at, :datetime
  end
end
