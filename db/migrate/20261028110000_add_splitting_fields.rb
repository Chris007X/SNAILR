class AddSplittingFields < ActiveRecord::Migration[8.1]
  def change
    # Chaque étape porte une durée en minutes et un type (action, defi, lecture, quiz, preuve, pause).
    add_column :steps, :duration_min, :integer
    add_column :steps, :kind, :string

    # Un appel, un cache : la réponse de l'IA est gardée, avec le nombre d'essais et le délai.
    add_column :objectives, :llm_response, :jsonb
    add_column :objectives, :llm_attempts, :integer, default: 0, null: false
    add_column :objectives, :llm_duration_ms, :integer
  end
end
