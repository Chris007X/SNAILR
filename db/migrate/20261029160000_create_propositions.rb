# Propositions de défis et d'étapes soumises par les personnes (29 octobre), acceptées par les votes.
class CreatePropositions < ActiveRecord::Migration[8.1]
  def change
    create_table :propositions do |t|
      t.references :user, null: false, foreign_key: true
      t.string :title, null: false
      t.string :categorie
      t.string :kind, null: false, default: "defi"       # defi ou etape
      t.string :status, null: false, default: "en_vote"  # en_vote ou acceptee
      t.integer :votes_count, null: false, default: 0
      t.timestamps
    end
    add_index :propositions, [:status, :votes_count]

    create_table :proposition_votes do |t|
      t.references :proposition, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.timestamps
    end
    add_index :proposition_votes, [:proposition_id, :user_id], unique: true
  end
end
