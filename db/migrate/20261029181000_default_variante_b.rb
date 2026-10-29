# Plus d'interrupteur A/B visible (29 octobre) : la version avec points est celle de tout le monde,
# une personne mineure reste servie en A par User#variant.
class DefaultVarianteB < ActiveRecord::Migration[8.1]
  def up
    change_column_default :users, :variante, from: "A", to: "B"
    execute "UPDATE users SET variante = 'B'"
  end

  def down
    change_column_default :users, :variante, from: "B", to: "A"
  end
end
