class CreateCatalogEvents < ActiveRecord::Migration[8.1]
  def change
    create_table :catalog_events do |t|
      t.string :external_id, null: false
      t.string :title, null: false
      t.text :description
      t.datetime :starts_at, null: false
      t.datetime :ends_at
      t.string :image_url
      t.string :url
      t.jsonb :raw, null: false, default: {}

      t.timestamps
    end

    add_index :catalog_events, :external_id, unique: true
    add_index :catalog_events, :starts_at
    add_check_constraint :catalog_events, "ends_at IS NULL OR ends_at >= starts_at",
                         name: "catalog_events_ends_after_starts"
  end
end
