# frozen_string_literal: true

require "fileutils"
require "stringio"
require "rails/generators"
require "generators/signoff/install/install_generator"

RSpec.describe Signoff::Generators::InstallGenerator do
  let(:destination) { File.expand_path("../../tmp/install_generator", __dir__) }

  def run_generator(args = [])
    ActiveRecord.timestamped_migrations = true if ActiveRecord.respond_to?(:timestamped_migrations=)

    original = $stdout
    $stdout = StringIO.new
    described_class.start(args, destination_root: destination)
  ensure
    $stdout = original
  end

  def read(glob)
    path = Dir[File.join(destination, glob)].first
    expect(path).not_to(be_nil, "expected a generated file matching #{glob}")
    File.read(path)
  end

  before do
    FileUtils.rm_rf(destination)
    FileUtils.mkdir_p(destination)
    run_generator
  end

  after { FileUtils.rm_rf(destination) }

  it "creates the events migration" do
    content = read("db/migrate/*_create_signoff_events.rb")

    expect(content).to match(/class CreateSignoffEvents < ActiveRecord::Migration\[\d+\.\d+\]/)
    expect(content).to include("create_table :signoff_events")
    expect(content).to match(/t\.jsonb\s+:metadata,\s+null: false, default: \{\}/)
    expect(content).to match(/t\.string\s+:workflowable_type, null: false/)
    expect(content).to match(/t\.string\s+:to_state,\s+null: false/)
    expect(content).to match(/t\.datetime :created_at,\s+null: false/)
  end

  it "adds the required indexes" do
    content = read("db/migrate/*_create_signoff_events.rb")

    expect(content).to include("add_index :signoff_events, :workflowable_type")
    expect(content).to include("add_index :signoff_events, :workflowable_id")
    expect(content).to include("add_index :signoff_events, :created_at")
    expect(content).to include("using: :gin")
    expect(content).to include("%i[workflowable_type workflowable_id created_at]")
  end

  it "creates the configuration initializer" do
    content = read("config/initializers/signoff.rb")

    expect(content).to include("Signoff.configure")
    expect(content).to include("config.user_class")
    expect(content).to include("config.track_ip_addresses")
  end
end
