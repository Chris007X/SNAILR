class AddVariantAndMinorToUsers < ActiveRecord::Migration[8.1]
  def change
    # Interrupteur A ou B (US12) et déclaration de minorité, qui force la version A.
    add_column :users, :variante, :string, null: false, default: "A"
    add_column :users, :mineur, :boolean, null: false, default: false
  end
end
