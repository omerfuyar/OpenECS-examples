-- Connections that fail, each in its own way, and what the net standard plugin says of them. A function that cannot do its work gives nothing, or
-- false, and why. A connection that fails later, as nobody listens or the other side closes it, has the status -1 from then on, and error says why.

local ecs = require("ecs")
local net = require("net")
local draw = require("draw")

local LOCAL = "127.0.0.1" -- the servers listen for this computer's programs only
local OTHER = "127.0.0.2" -- this computer too, by an address that the certificate is not for

-- the certificate of the echo plugin, which nobody trusts: it is for localhost and 127.0.0.1
local CERTIFICATE = ecs.plugin.folder .. "../echo/certificate.pem"
local KEY = ecs.plugin.folder .. "../echo/key.pem"
local OTHER_KEY = ecs.plugin.folder .. "other-key.pem" -- the key of no certificate; as the echo plugin's, it was made for this example, and is not secret

-- each panel's state is an object of Failures, whose functions are methods
local Failures = {}
Failures.__index = Failures

function Failures.create(panel)
  local state = setmetatable({ panel = panel, said = {}, order = {}, connections = {}, ends = {}, words = "", told = 0 }, Failures)

  local _, why = net.listenTLS(LOCAL, 0, "missing.pem", KEY)
  state:say("a server without its certificate", why)
  _, why = net.listenTLS(LOCAL, 0, CERTIFICATE, "missing.pem")
  state:say("a server without its key", why)
  _, why = net.listenTLS(LOCAL, 0, CERTIFICATE, OTHER_KEY)
  state:say("a server with another key", why)
  _, why = net.trust("missing.pem")
  state:say("certificates that are not there", why)

  -- nobody listens on port 1 of this computer
  state.connections["a port where nobody listens"] = assert(net.connect(LOCAL, 1))

  -- the server says goodbye and closes; the watch is told of both, so nothing asks again and again
  state.server = assert(net.listen(LOCAL, 0))
  local reader = assert(net.connect(LOCAL, state.server:port()))
  state.reader = reader
  assert(reader:watch(function()
    state.told += 1
    state.words ..= reader:receive(1024)

    if reader:status() == -1 then
      state:say("a server that closed", reader:error())
      _, why = reader:send("hello?")
      state:say("a line sent after it", why)
    end
  end))

  state.untrusted = assert(net.listenTLS(LOCAL, 0, CERTIFICATE, KEY))
  state.elsewhere = assert(net.listenTLS(OTHER, 0, CERTIFICATE, KEY))
  state.connections["a certificate that nobody trusts"] = assert(net.connectTLS(LOCAL, state.untrusted:port()))

  state.timer = ecs.timer.start(0.02, true, function()
    state:poll()
  end)

  return state
end

function Failures:destroy()
  self.timer:stop()
end

-- notes what was said of a case
function Failures:say(case, words)
  self.said[case] = words
  self.order[#self.order + 1] = case
  self.panel:redraw()
end

-- asking a connection for its status moves it on, so the timer asks each one that waits, on both sides
function Failures:poll()
  local accepted = self.server:accept()

  if accepted then
    accepted:send("goodbye")
    accepted:close()
  end

  self.ends[#self.ends + 1] = self.untrusted:accept()
  self.ends[#self.ends + 1] = self.elsewhere:accept()

  for _, connection in ipairs(self.ends) do
    connection:status()
  end

  for case, connection in pairs(self.connections) do
    if connection:status() == -1 then
      self.connections[case] = nil
      self:say(case, connection:error())
    end
  end

  -- trusted from now on, the same certificate is still not for the other address
  if self.said["a certificate that nobody trusts"] and not self.trusted then
    self.trusted = assert(net.trust(CERTIFICATE))
    self.connections["a certificate for another host"] = assert(net.connectTLS(OTHER, self.elsewhere:port()))
  end
end

function Failures:draw(surface)
  surface:fill(0, 0, surface.width, surface.height, "panel")
  local font, y = draw.font("ui"), 16

  for _, case in ipairs(self.order) do
    draw.text(surface, font, case, 16, y, 14, "textDim")
    draw.text(surface, font, self.said[case], 16, y + 20, 16, "text")
    y += 52
  end
end

ecs.panel.registerType({
  name = "panel",
  title = "Failures",

  create = Failures.create,

  destroy = Failures.destroy,

  draw = Failures.draw,

  -- what the test reads
  testState = function(self)
    return { said = self.said, count = #self.order, words = self.words, told = self.told }
  end,
})
