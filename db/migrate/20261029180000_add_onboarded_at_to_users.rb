# L'entrée en deux écrans (29 octobre) : on note quand une personne l'a passée.
class AddOnboardedAtToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :onboarded_at, :datetime
  end
end
