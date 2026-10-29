# Ce que chaque étape a rapporté (29 octobre) : ses points sont dans xp_reward ; ici le badge, le palier franchi,
# le trophée et le cadeau qu'elle a débloqués, gardés tels qu'ils sont tombés.
class AddRecompensesToSteps < ActiveRecord::Migration[8.1]
  def change
    add_column :steps, :recompenses, :jsonb, default: [], null: false
  end
end
