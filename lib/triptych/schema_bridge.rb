# frozen_string_literal: true

require "securerandom"
require "json"

module Triptych
  # Ensures `::Obj` and `::Conx` base classes exist whether Triptych is running
  # mounted inside VAMP (which defines `app/models/obj.rb` & `conx.rb` against
  # `storage/db/primary`) or standalone in unit tests / future extracted app.
  module SchemaBridge
    module_function

    def ensure_models!
      return if defined?(::Obj) && defined?(::Conx)

      require "active_record"
      base = defined?(::ApplicationRecord) ? ::ApplicationRecord : ActiveRecord::Base

      unless defined?(::Obj)
        obj_cls = Class.new(base) do
          self.table_name = "objs"
          before_validation :ensure_obj_defaults

          scope :active, -> { where(deleted_at: nil) }
          scope :ordered, -> { order(Arel.sql("COALESCE(seq, 0) ASC, created_at ASC")) }

          def soft_delete! = update!(deleted_at: Time.now)
          def deleted? = !deleted_at.nil?

          def data_hash
            raw = self[:data]
            case raw
            when Hash then raw
            when String then raw.empty? ? {} : JSON.parse(raw)
            else {}
            end
          rescue JSON::ParserError
            {}
          end

          def settings_hash
            raw = self[:settings]
            case raw
            when Hash then raw
            when String then raw.empty? ? {} : JSON.parse(raw)
            else {}
            end
          rescue JSON::ParserError
            {}
          end

          def read_data(key, default = nil)
            h = data_hash
            k = key.to_s
            h.key?(k) ? h[k] : default
          end

          def write_data(key, value)
            merged = data_hash.dup
            merged[key.to_s] = value
            self[:data] = merged
          end

          def read_setting(key, default = nil)
            h = settings_hash
            k = key.to_s
            h.key?(k) ? h[k] : default
          end

          def write_setting(key, value)
            merged = settings_hash.dup
            merged[key.to_s] = value
            self[:settings] = merged
          end

          def self.data_attr(*names, default: nil)
            names.each do |attr_name|
              key = attr_name.to_s
              define_method(attr_name) do
                val = read_data(key, nil)
                val.nil? ? (default.respond_to?(:dup) && !default.is_a?(Numeric) && !default.is_a?(Symbol) && default != true && default != false ? default.dup : default) : val
              end
              define_method("#{attr_name}=") { |val| write_data(key, val) }
            end
          end

          def self.settings_attr(*names, default: nil)
            names.each do |attr_name|
              key = attr_name.to_s
              define_method(attr_name) do
                val = read_setting(key, nil)
                val.nil? ? (default.respond_to?(:dup) && !default.is_a?(Numeric) && !default.is_a?(Symbol) && default != true && default != false ? default.dup : default) : val
              end
              define_method("#{attr_name}=") { |val| write_setting(key, val) }
            end
          end

          private

          def ensure_obj_defaults
            self.id ||= SecureRandom.uuid
            self[:data] = data_hash
            self[:settings] = settings_hash
          end
        end
        Object.const_set(:Obj, obj_cls)
      end

      unless defined?(::Conx)
        conx_cls = Class.new(base) do
          self.table_name = "conxs"
          before_validation :ensure_conx_defaults

          scope :active, -> { where(deleted_at: nil) }
          scope :ordered, -> { order(Arel.sql("COALESCE(seq, 0) ASC, created_at ASC")) }

          def soft_delete! = update!(deleted_at: Time.now)

          def data_hash
            raw = self[:data]
            case raw
            when Hash then raw
            when String then raw.empty? ? {} : JSON.parse(raw)
            else {}
            end
          rescue JSON::ParserError
            {}
          end

          def settings_hash
            raw = self[:settings]
            case raw
            when Hash then raw
            when String then raw.empty? ? {} : JSON.parse(raw)
            else {}
            end
          rescue JSON::ParserError
            {}
          end

          def read_data(key, default = nil)
            h = data_hash
            k = key.to_s
            h.key?(k) ? h[k] : default
          end

          def write_data(key, value)
            merged = data_hash.dup
            merged[key.to_s] = value
            self[:data] = merged
          end

          def self.data_attr(*names, default: nil)
            names.each do |attr_name|
              key = attr_name.to_s
              define_method(attr_name) do
                val = read_data(key, nil)
                val.nil? ? (default.respond_to?(:dup) && !default.is_a?(Numeric) && !default.is_a?(Symbol) && default != true && default != false ? default.dup : default) : val
              end
              define_method("#{attr_name}=") { |val| write_data(key, val) }
            end
          end

          private

          def ensure_conx_defaults
            self.id ||= SecureRandom.uuid
            self[:data] = data_hash
            self[:settings] = settings_hash
          end
        end
        Object.const_set(:Conx, conx_cls)
      end
    end

    # Creates an in-memory SQLite schema mirroring VAMP's `objs`, `conxs`, and
    # `triptych_works` / `triptych_sections` tables for fast standalone tests.
    def boot_in_memory_sqlite!
      require "active_record"
      ActiveRecord::Base.establish_connection(adapter: "sqlite3", database: ":memory:")
      ActiveRecord::Schema.define do
        suppress_messages do
          create_table :objs, id: :string, force: true do |t|
            t.string :alt_id
            t.text :content
            t.json :data
            t.datetime :deleted_at
            t.string :description
            t.string :frmt
            t.string :group_id
            t.string :loc_id
            t.string :name
            t.string :owner_id
            t.string :parent_id
            t.integer :seq
            t.json :settings
            t.string :status
            t.text :summary
            t.string :type
            t.timestamps null: true
          end

          create_table :conxs, id: :string, force: true do |t|
            t.json :data
            t.datetime :deleted_at
            t.string :description
            t.string :dst_id
            t.string :name
            t.string :parent_id
            t.integer :seq
            t.json :settings
            t.string :src_id
            t.string :status
            t.string :type
            t.timestamps null: true
          end

          create_table :triptych_works, force: true do |t|
            t.string :slug, null: false
            t.string :title, null: false
            t.string :archetype_key
            t.json :tags, default: []
            t.timestamps
          end
        end
      end
      ensure_models!
    end
  end
end
