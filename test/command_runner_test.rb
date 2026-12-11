# frozen_string_literal: true

require "test_helper"

class CommandRunnerTest < ActiveSupport::TestCase
  test "kills a processor that runs past its deadline" do
    error = assert_raises(ActiveStorageMetadataStripper::Error) do
      ActiveStorageMetadataStripper::CommandRunner.call(RbConfig.ruby, "-e", "sleep 10", timeout: 0.2)
    end

    assert_equal "File metadata processor timed out", error.message
  end

  test "refuses runaway verification output" do
    error = assert_raises(ActiveStorageMetadataStripper::Error) do
      ActiveStorageMetadataStripper::CommandRunner.call(RbConfig.ruby, "-e", "$stdout.write('x' * 70_000)",
                                                        capture_output: true)
    end

    assert_equal "File metadata verification output exceeded the safe limit", error.message
  end

  test "a missing processor is an error" do
    assert_raises(ActiveStorageMetadataStripper::Error) do
      ActiveStorageMetadataStripper::CommandRunner.call("/nonexistent/exiftool")
    end
  end
end
