# frozen_string_literal: true

require "timeout"

module ActiveStorageMetadataStripper
  # Runs a command without a shell, under a deadline, killing its whole process
  # group when time runs out. Output is captured only when asked for, and capped.
  module CommandRunner
    Result = Data.define(:status, :output)

    OUTPUT_LIMIT = 64 * 1024

    module_function

    # Every branch is cleanup of a pipe, a thread or a process group.
    def call(*command, capture_output: false, timeout: ActiveStorageMetadataStripper.command_timeout) # rubocop:disable Metrics/AbcSize, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
      reader, writer = IO.pipe if capture_output
      pid = Process.spawn(*command, out: capture_output ? writer : File::NULL, err: File::NULL, pgroup: true)
      writer&.close
      writer = nil
      output_reader = Thread.new { drain(reader) } if reader

      _completed_pid, status = Timeout.timeout(timeout) { Process.wait2(pid) }
      pid = nil
      output = output_reader ? output_reader.value : ""
      raise Error, "File metadata verification output exceeded the safe limit" if output.bytesize > OUTPUT_LIMIT

      Result.new(status:, output:)
    rescue Timeout::Error
      terminate(pid)
      pid = nil
      raise Error, "File metadata processor timed out"
    rescue Errno::ENOENT => e
      raise Error, "File metadata processor is unavailable", cause: e
    ensure
      writer&.close
      reader&.close unless reader&.closed?
      terminate(pid) if pid
      output_reader&.join(1)
    end

    def available?(executable)
      ENV.fetch("PATH", "").split(File::PATH_SEPARATOR).any? do |directory|
        File.executable?(File.join(directory, executable))
      end
    end

    def drain(reader)
      output = +""

      loop do
        chunk = reader.readpartial(16 * 1024)
        remaining = (OUTPUT_LIMIT + 1) - output.bytesize
        output << chunk.byteslice(0, remaining) if remaining.positive?
      end
    rescue IOError
      output
    end

    def terminate(pid)
      return unless pid

      Process.kill("KILL", -pid)
      Process.wait(pid)
    rescue Errno::ESRCH, Errno::ECHILD
      nil
    end
  end
end
