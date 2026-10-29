class AddAnonymousTokenToUsers < ActiveRecord::Migration[8.1]
  def change
    # Un visiteur sans compte est un User identifié par ce jeton (cookie signé + base).
    add_column :users, :anonymous_token, :string
    add_index :users, :anonymous_token, unique: true

    # L'e-mail devient facultatif : plusieurs visiteurs anonymes ne peuvent pas partager "".
    change_column_default :users, :email, from: "", to: nil
    change_column_null :users, :email, true
  end
end
