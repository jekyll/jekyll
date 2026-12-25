# frozen_string_literal: true

require "socket"

require_relative "websockets"

module Jekyll
  module Commands
    class Serve
      class LiveReloadReactor
        attr_reader :started_event, :stopped_event, :thread

        def initialize
          @websockets = []
          @websockets_mutex = Mutex.new
          @connections_count = 0
          @running = false
          @server = nil
          @client_threads = []
          @started_event = Utils::ThreadEvent.new
          @stopped_event = Utils::ThreadEvent.new
        end

        def stop
          @running = false
          close_server
          close_websockets
          Jekyll.logger.debug "LiveReload Server:", "halted"
        end

        def running?
          @running
        end

        def handle_websockets_event(websocket)
          websocket.onopen { |handshake| connect(websocket, handshake) }
          websocket.onclose { disconnect(websocket) }
          websocket.onmessage { |msg| print_message(msg) }
          websocket.onerror { |error| log_error(error) }
        end

        def start(opts)
          @thread = Thread.new do
            run_server(opts)
          end
          @thread.abort_on_exception = true
        end

        # For a description of the protocol see
        # http://feedback.livereload.com/knowledgebase/articles/86174-livereload-protocol
        def reload(pages)
          sockets = @websockets_mutex.synchronize { @websockets.dup }
          pages.each do |p|
            json_message = JSON.dump(
              :command => "reload",
              :path    => p.url,
              :liveCSS => true
            )

            Jekyll.logger.debug "LiveReload:", "Reloading URL #{p.url.inspect}"
            sockets.each { |ws| ws.send(json_message) }
          end
        end

        private

        def run_server(opts)
          @server = TCPServer.new(opts["host"], opts["livereload_port"])
          @running = true
          @started_event.set

          host = opts["host"].include?(":") ? "[#{opts["host"]}]" : opts["host"]
          Jekyll.logger.info "LiveReload address:",
                             "http://#{host}:#{opts["livereload_port"]}"

          accept_loop(opts)
        rescue IOError, Errno::EBADF
          # Expected when @server is closed by #stop
        ensure
          @running = false
          close_server
          close_websockets
          @client_threads.each { |t| t.join(1) }
          @stopped_event.set
        end

        def accept_loop(opts)
          while @running
            ready = IO.select([@server], nil, nil, 0.25)
            next unless ready

            client = @server.accept_nonblock(:exception => false)
            next if client == :wait_readable

            spawn_client(client, opts)
          end
        end

        def spawn_client(client, opts)
          @client_threads.select!(&:alive?)
          @client_threads << Thread.new(client) do |sock|
            ws = HttpAwareConnection.new(sock, opts)
            handle_websockets_event(ws)
            ws.run
          end
        end

        def close_server
          return unless @server

          @server.close unless @server.closed?
        rescue IOError
          nil
        end

        def close_websockets
          sockets = @websockets_mutex.synchronize { @websockets.dup }
          sockets.each(&:close)
        end

        def connect(websocket, handshake)
          @websockets_mutex.synchronize do
            @connections_count += 1
            if @connections_count == 1
              message = "Browser connected"
              message += " over SSL/TLS" if handshake.secure?
              Jekyll.logger.info "LiveReload:", message
            end
            @websockets << websocket
          end

          websocket.send(
            JSON.dump(
              :command    => "hello",
              :protocols  => ["http://livereload.com/protocols/official-7"],
              :serverName => "jekyll"
            )
          )
        end

        def disconnect(websocket)
          @websockets_mutex.synchronize { @websockets.delete(websocket) }
        end

        def print_message(json_message)
          msg = JSON.parse(json_message)
          # Not sure what the 'url' command even does in LiveReload. The spec is silent
          # on its purpose.
          Jekyll.logger.info "LiveReload:", "Browser URL: #{msg["url"]}" if msg["command"] == "url"
        end

        def log_error(error)
          Jekyll.logger.error "LiveReload experienced an error. " \
                              "Run with --trace for more information."
          raise error
        end
      end
    end
  end
end
