-- Fetches each typed URL with the web standard plugin, and shows the answer's status, type and first line.
-- So the example works without the internet, the plugin also serves two pages on this computer with net, on free ports of 127.0.0.1, over HTTP and HTTPS.
-- A request runs in the background, and a function gets it once it is done, so the program never waits for the network.
-- A ws:// URL opens a WebSocket connection, here to the plugin's echo server at ws://127.0.0.1:<port>/echo: then each typed line is a message, and bye closes it.

local ecs = require("ecs")
local web = require("web")
local net = require("net")
local draw = require("draw")
local websocket = require("websocket") -- the server side of WebSocket, in websocket.lua of the plugin's folder

local SIZE = 16
local PAGES = { ["/"] = "Hello from OpenECS", ["/plain"] = "A plain page" }

-- port 0 asks the system for a free port, so parallel tests never clash
-- the certificate and its key were made for this example, for this computer, and are not secret; it is nobody's trusted one, so web is told to trust it
local server = net.listen("127.0.0.1", 0)
local secureServer = net.listenTLS("127.0.0.1", 0, ecs.plugin.folder .. "certificate.pem", ecs.plugin.folder .. "key.pem")
web.trust(ecs.plugin.folder .. "certificate.pem")
local plainURL = "http://127.0.0.1:" .. (server and server:port() or 0)
local secureURL = "https://127.0.0.1:" .. (secureServer and secureServer:port() or 0)
-- pages that moved: web follows to HTTPS from both, but never from HTTPS to HTTP
local MOVED = { ["/safer"] = secureURL .. "/plain", ["/unsafe"] = plainURL .. "/plain" }
local clients = {} -- the servers' connections, until each closes
local log = { server and secureServer and ("Serving %s/ and %s/"):format(plainURL, secureURL) or "Cannot serve on 127.0.0.1" }
local socket                    -- the WebSocket connection that typed lines go to, and its state

-- the plugin's own event: every panel draws again when it comes, as the panel type's redrawOn names it
ecs.event.declare("logged", "A line was added to the log: its text")

local function add(line)
  log[#log + 1] = line
  ecs.event.emit("fetch.logged", line)
end

-- the answer to what a client sent: a page for a GET of one, the new place of one that moved, 404 for another path, and 400 for anything else
local function answer(received)
  local path = received:match("^GET (%S+)")
  local page, place = PAGES[path], MOVED[path]
  local status = page and "200 OK" or place and "302 Found" or path and "404 Not Found" or "400 Bad Request"
  page = page or status:sub(5)
  return ("HTTP/1.1 %s\r\n%sContent-Type: text/plain\r\nContent-Length: %d\r\nConnection: close\r\n\r\n%s"):format(status,
    place and "Location: " .. place .. "\r\n" or "", #page, page)
end

-- what an echo client sent: each whole frame is answered, a text or bytes with the same message, and a close or bye with a close
local function echo(client)
  while true do
    local opcode, payload, rest = websocket.decode(client.pending)

    if not opcode then
      return
    end

    client.pending = rest

    if opcode == websocket.CLOSE or payload == "bye" then
      client.connection:send(websocket.encode(websocket.CLOSE, ""))
      client.connection:close()
      return
    elseif opcode == websocket.PING then
      client.connection:send(websocket.encode(websocket.PONG, payload))
    elseif opcode == websocket.TEXT or opcode == websocket.BINARY then
      client.connection:send(websocket.encode(opcode, payload))
    end
  end
end

-- the state of the WebSocket connection, and the messages that arrived; web keeps them until they are taken
local function poll()
  local status = socket.handle:status()

  -- web works on a thread of its own, so the connection may open, and a message arrive, after its status is read; a message means it is open
  local function opened()
    if not socket.open then
      socket.open = true
      add("Connected to " .. socket.url)
    end
  end

  if status == 1 then
    opened()
  end

  while true do
    local message, kind = socket.handle:receive()

    if not kind then
      break
    end

    opened()
    add(("Echo (%s): %s"):format(kind, message))
  end

  if status == -1 then
    add("Closed: " .. socket.handle:error())
    socket.handle:close()
    socket = nil
  end
end

-- every 50 ms: accept the servers' clients and answer each, and look at the WebSocket connection
local timer = ecs.timer.start(0.05, true, function()
  for _, each in ipairs(server and secureServer and { server, secureServer } or {}) do
    local connection = each:accept()

    if connection then
      clients[#clients + 1] = { connection = connection, answered = false, pending = "" }
    end
  end

  -- a client is kept until it closes, so what was sent to it leaves first
  for i = #clients, 1, -1 do
    local client = clients[i]
    local received = client.connection:receive(4096)

    -- a request for a WebSocket on /echo turns the connection into one, whose frames go on in both directions; it starts with a greeting
    if received ~= "" and client.websocket then
      client.pending ..= received
      echo(client)
    elseif received ~= "" and not client.answered then
      local upgrade = received:match("^GET /echo ") and websocket.handshake(received)
      client.connection:send(upgrade or answer(received))
      client.answered, client.websocket = true, upgrade ~= nil

      if upgrade then
        client.connection:send(websocket.encode(websocket.TEXT, "Hello from the echo server"))
      end
    end

    if client.connection:status() == -1 then
      table.remove(clients, i)
    end
  end

  if socket then
    poll()
  end
end)

-- each panel's state is an object of Fetch, whose functions are methods
local Fetch = {}
Fetch.__index = Fetch

function Fetch.create(panel)
  panel:setTextInput(true)
  return setmetatable({ panel = panel, line = "" }, Fetch)
end

function Fetch:draw(surface)
  surface:fill(0, 0, surface.width, surface.height, "panel")
  local _, height = draw.font("ui"):measure("Ag", SIZE, surface.scale)
  local lines = math.max(1, math.floor(surface.height / surface.scale / height) - 2)
  local first = math.max(1, #log - lines + 1)

  -- the last lines of the log, then the URL being typed
  for i = first, #log do
    draw.text(surface, draw.font("ui"), log[i], 12, 12 + (i - first) * height, SIZE, "text")
  end

  draw.text(surface, draw.font("ui"), "URL: " .. self.line, 12, 12 + lines * height, SIZE, "accent")
end

function Fetch:event(event)
  if event.type == "text" then
    self.line = self.line .. event.text
  elseif event.type == "keyDown" and event.key == "Backspace" then
    self.line = self.line:sub(1, -2)
  elseif event.type == "keyDown" and event.key == "Return" and socket and not self.line:find("^%a+://") then
    -- a line that is not a URL is a message to the WebSocket connection; web sends it in the background, once the connection is open
    socket.handle:send(self.line, true)
    self.line = ""
  elseif event.type == "keyDown" and event.key == "Return" and self.line:find("^wss?://") then
    -- web.socket starts a connection and gives its handle at once; its self and its messages are asked for with its methods, as with net
    if socket then
      socket.handle:close()
    end

    local handle, reason = web.socket(self.line)
    socket = handle and { handle = handle, url = self.line, open = false }
    add(handle and "Connecting to " .. self.line or reason)
    self.line = ""
  elseif event.type == "keyDown" and event.key == "Return" and self.line ~= "" then
    -- web.get starts a request and gives its handle at once; web.request takes a method, headers and a body too
    -- web keeps the function, and calls it on the main thread once the request is done, even if the handle is dropped
    -- web asks for a compressed answer and uses HTTP/2 when an HTTPS server offers it; the body comes unpacked
    local url = self.line

    local request, reason = web.get(url, function(done)
      -- status is the HTTP status, or -1 if the request failed
      local status = done:status()

      if status > 0 then
        add(("%d %s: %s"):format(status, done:header("Content-Type") or "?", done:body():match("[^\n]*")))
      else
        add("Failed: " .. done:error())
      end

      add("  for " .. url)
    end)

    if not request then
      add(reason)
    end

    self.line = ""
  else
    return
  end

  self.panel:redraw()
end

ecs.panel.registerType({
  name = "panel",
  title = "Fetch",
  redrawOn = { "fetch.logged" },

  create = Fetch.create,

  draw = Fetch.draw,

  event = Fetch.event,
})

-- the log is the plugin's saved state, so the test can read it; the timer stops before the program exits
ecs.plugin.register({
  stateVersion = 1,
  saveState = function()
    return { log = log }
  end,
  restoreState = function() end,
  destroy = function()
    timer:stop()
  end,
})
