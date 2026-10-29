class AddReponses < ActiveRecord::Migration[8.1]
  def change
    # Étape de type « réponse » (US24) : les libellés des champs attendus (1 à 3)
    add_column :steps, :champs, :jsonb

    # Les réponses envoyées, jamais effacées : elles nourrissent Réalisations (F36)
    create_table :reponses do |t|
      t.references :step, null: false, foreign_key: true
      t.jsonb :contenus, null: false, default: []
      t.string :verdict, null: false            # aidee ou acceptee
      t.text :aide                              # le texte d'aide du LLM, s'il y en a eu
      t.datetime :created_at, null: false
    end
  end
end
