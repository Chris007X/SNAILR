class AddParentToSteps < ActiveRecord::Migration[8.1]
  def change
    # Sous-étapes (US11) : une étape peut être redécoupée en une sous-spirale, profondeur 2 au plus.
    add_reference :steps, :parent, foreign_key: { to_table: :steps }
    add_column :steps, :substeps_status, :string
  end
end
