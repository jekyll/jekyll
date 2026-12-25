# frozen_string_literal: true

require "base64"
require "digest/sha1"

module Jekyll
  module Commands
    class Serve
      # The LiveReload protocol requires the server to serve livereload.js over HTTP
      # despite the fact that the protocol itself uses WebSockets. This connection
      # class handles both HTTP requests for livereload.js and RFC 6455 WebSocket
      # connections using only the Ruby standard library.
      class HttpAwareConnection
        WEBSOCKET_GUID = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"
        MAX_HEADER_BYTES = 16 * 1024

        Handshake = Struct.new(:secure?)

        attr_reader :reload_body, :reload_size

        def initialize(socket, _opts = {})
          @socket = socket
          @write_mutex = Mutex.new
          @closed = false

          reload_file = File.join(Serve.singleton_class::LIVERELOAD_DIR, "livereload.js")
          @reload_body = File.read(reload_file)
          @reload_size = @reload_body.bytesize
        end

        def onopen(&block)
          @onopen = block
        end

        def onclose(&block)
          @onclose = block
        end

        def onmessage(&block)
          @onmessage = block
        end

        def onerror(&block)
          @onerror = block
        end

        def run
          request_line, headers = read_http_request
          return unless request_line

          method, path = request_line.split(" ", 3)
          if upgrade_request?(method, headers)
            handle_websocket(headers)
          elsif method == "GET" && path&.start_with?("/livereload.js")
            serve_livereload_js
          else
            serve_bad_request
          end
        rescue IOError, Errno::ECONNRESET, Errno::EPIPE, Errno::EBADF
          # Client disconnected or server shutting down
        rescue StandardError => e
          @onerror&.call(e)
        ensure
          close
        end

        def send(message)
          write_frame(0x1, message.to_s.b)
        end

        def close
          return if @closed

          @closed = true
          begin
            @socket.close unless @socket.closed?
          rescue IOError
            nil
          end
        end

        private

        def read_http_request
          raw = +""
          while (line = @socket.gets)
            raw << line
            break if raw.bytesize > MAX_HEADER_BYTES
            break if line.strip.empty?
          end
          return nil if raw.empty?

          lines = raw.split(%r!\r?\n!)
          request_line = lines.shift
          headers = {}
          lines.each do |header_line|
            key, value = header_line.split(":", 2)
            next unless key && value

            headers[key.strip.downcase] = value.strip
          end
          [request_line, headers]
        end

        def upgrade_request?(method, headers)
          method == "GET" &&
            headers["upgrade"]&.downcase == "websocket" &&
            headers["sec-websocket-key"]
        end

        def serve_livereload_js
          headers = [
            "HTTP/1.1 200 OK",
            "Content-Type: application/javascript",
            "Content-Length: #{reload_size}",
            "Connection: close",
            "",
            "",
          ].join("\r\n")
          @socket.write(headers)
          @socket.write(reload_body)
        end

        def serve_bad_request
          body = "This port only serves livereload.js over HTTP.\n"
          headers = [
            "HTTP/1.1 400 Bad Request",
            "Content-Type: text/plain",
            "Content-Length: #{body.bytesize}",
            "Connection: close",
            "",
            "",
          ].join("\r\n")
          @socket.write(headers)
          @socket.write(body)
        end

        def handle_websocket(headers)
          accept = Base64.strict_encode64(
            Digest::SHA1.digest("#{headers["sec-websocket-key"]}#{WEBSOCKET_GUID}")
          )
          response = [
            "HTTP/1.1 101 Switching Protocols",
            "Upgrade: websocket",
            "Connection: Upgrade",
            "Sec-WebSocket-Accept: #{accept}",
            "",
            "",
          ].join("\r\n")
          @socket.write(response)

          @onopen&.call(Handshake.new(false))
          read_frames
        ensure
          @onclose&.call
        end

        def read_frames
          loop do
            frame = read_single_frame
            break unless frame

            opcode, payload = frame
            break unless dispatch_frame(opcode, payload)
          end
        end

        def read_single_frame
          first_two = @socket.read(2)
          return nil unless first_two && first_two.bytesize == 2

          byte1, byte2 = first_two.bytes
          length = read_payload_length(byte2 & 0x7F)
          return nil unless length

          mask_key = (byte2 & 0x80).zero? ? nil : @socket.read(4)
          payload = length.zero? ? "".b : @socket.read(length)
          return nil if payload.nil? || payload.bytesize < length

          payload = unmask(payload, mask_key) if mask_key
          [byte1 & 0x0F, payload]
        end

        def dispatch_frame(opcode, payload)
          case opcode
          when 0x1
            @onmessage&.call(payload.force_encoding(Encoding::UTF_8))
          when 0x8
            write_frame(0x8, "".b)
            return false
          when 0x9
            write_frame(0xA, payload)
          end
          true
        end

        def read_payload_length(length)
          if length == 126
            bytes = @socket.read(2)
            bytes&.bytesize == 2 ? bytes.unpack1("n") : nil
          elsif length == 127
            bytes = @socket.read(8)
            bytes&.bytesize == 8 ? bytes.unpack1("Q>") : nil
          else
            length
          end
        end

        def unmask(payload, mask_key)
          mask_bytes = mask_key.bytes
          payload.bytes.each_with_index.map { |b, i| b ^ mask_bytes[i % 4] }.pack("C*")
        end

        def write_frame(opcode, payload)
          return if @closed

          header = [0x80 | opcode]
          len = payload.bytesize
          if len < 126
            header << len
          elsif len < 65_536
            header << 126
            header.concat([len].pack("n").bytes)
          else
            header << 127
            header.concat([len].pack("Q>").bytes)
          end

          frame = header.pack("C*") + payload
          @write_mutex.synchronize do
            @socket.write(frame) unless @closed || @socket.closed?
          end
        rescue IOError, Errno::EPIPE, Errno::ECONNRESET
          close
        end
      end
    end
  end
end
