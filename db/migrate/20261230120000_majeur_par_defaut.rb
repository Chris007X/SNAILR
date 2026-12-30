# Plus de question d'âge à l'entrée (30 déc. 2026) : les nouveaux utilisateurs sont considérés comme majeurs.
# La case « J'ai 18 ans ou plus » reste dans Compte pour qui veut la décocher.
class MajeurParDefaut < ActiveRecord::Migration[8.1]
  def change
    change_column_default :users, :majeur, from: false, to: true
  end
end
