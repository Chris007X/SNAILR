# Une majuscule à la première lettre des défis et des propositions déjà enregistrés (29 octobre)
class CapitaliserTitresDesDefis < ActiveRecord::Migration[8.1]
  def up
    execute <<~SQL
      UPDATE objectives SET title = upper(left(title, 1)) || substr(title, 2) WHERE title <> '' AND left(title, 1) <> upper(left(title, 1));
      UPDATE propositions SET title = upper(left(title, 1)) || substr(title, 2) WHERE title <> '' AND left(title, 1) <> upper(left(title, 1));
    SQL
  end

  def down
  end
end
