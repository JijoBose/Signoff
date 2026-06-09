# frozen_string_literal: true

require "fileutils"
require "stringio"
require "rails/generators"
require "generators/signoff/model/model_generator"

RSpec.describe Signoff::Generators::ModelGenerator do
  let(:destination) { File.expand_path("../../tmp/model_generator", __dir__) }

  def run_generator(args)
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
  end

  after { FileUtils.rm_rf(destination) }

  it "adds the default state column" do
    run_generator(["ExpenseReport"])
    content = read("db/migrate/*_add_approval_state_to_expense_reports.rb")

    expect(content).to include("class AddApprovalStateToExpenseReports")
    expect(content).to include("add_column :expense_reports, :approval_state, :string")
    expect(content).to include('default: "draft"')
    expect(content).to include("add_index :expense_reports, :approval_state")
  end

  it "supports a custom column and initial state" do
    run_generator(["Invoice", "--column=workflow_state", "--initial=pending"])
    content = read("db/migrate/*_add_workflow_state_to_invoices.rb")

    expect(content).to include("class AddWorkflowStateToInvoices")
    expect(content).to include("add_column :invoices, :workflow_state, :string")
    expect(content).to include('default: "pending"')
  end
end
