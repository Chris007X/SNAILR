class AddDoneAtToSteps < ActiveRecord::Migration[8.1]
  def change
    # Date de validation d'une étape : une fois posée, elle ne repasse jamais à vide.
    add_column :steps, :done_at, :datetime
  end
end
