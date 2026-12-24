# frozen_string_literal: true

require "helper"

class TestCommand < JekyllUnitTest
  context "when calling .add_build_options" do
    should "add common options" do
      cmd = Object.new
      mocks_expect(cmd).to receive(:option).at_least(:once)
      Command.add_build_options(cmd)
    end
  end

  context "when calling .process_with_graceful_fail" do
    should "exit with a non-zero status without printing the exception backtrace" do
      cmd = Struct.new(:name, :trace).new("build", false)
      failing = Class.new do
        def self.process(_options)
          raise "command failed"
        end
      end

      output = capture_output do
        _out, err = capture_subprocess_io do
          error = assert_raises(SystemExit) do
            Command.process_with_graceful_fail(cmd, {}, failing)
          end
          refute_equal 0, error.status
        end
        refute_match "command failed", err
      end

      assert_match "Please append `--trace`", output
    end
  end

  context "when calling .process_site" do
    context "when fatal error occurs" do
      should "exit with non-zero error code" do
        site = Object.new
        def site.process
          raise Jekyll::Errors::FatalException
        end
        error = assert_raises(SystemExit) { Command.process_site(site) }
        refute_equal 0, error.status
      end
    end
  end
end
