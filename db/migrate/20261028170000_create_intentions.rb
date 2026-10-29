class CreateIntentions < ActiveRecord::Migration[8.1]
  def change
    # Intention d'implémentation (US21) : où et quand la personne fera la prochaine étape.
    create_table :intentions do |t|
      t.references :step, null: false, foreign_key: true
      t.string :place
      t.datetime :at
      t.datetime :created_at, null: false
    end
  end
end
