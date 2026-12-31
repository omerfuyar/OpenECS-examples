-- a typed URL is fetched in the background: the plugin's own pages, one it does not have, and HTTPS from a server that speaks plain HTTP
-- HTTPS works with a certificate that the plugin trusts, and a request over it follows no redirect to plain HTTP
-- a ws:// URL opens a WebSocket connection to the plugin's echo server, which greets, echoes each typed line, and closes after bye

-- waits until the log has a number of lines, and gives the log
local function waitFor(test, count)
  return test.waitUntil(function()
    local log = test.session().pluginState.fetch.state.log
    return #log >= count and log
  end, 10, ("line %d of the log"):format(count))
end

local function fetch(test, url)
  test.text(url)
  test.key("Return")
end

return {
  preset = "preset.lua",
  run = function(test)
    local base, secure = assert(test.session().pluginState.fetch.state.log[1]:match("^Serving (http://127.0.0.1:%d+)/ and (https://127.0.0.1:%d+)/$"))
    local port = base:match("%d+$")
    fetch(test, base .. "/")

    -- the plugin drops the request's handle; web keeps the request until its function has it
    collectgarbage()
    test.match(waitFor(test, 3), { ("Serving %s/ and %s/"):format(base, secure), "200 text/plain: Hello from OpenECS", "  for " .. base .. "/" })

    fetch(test, base .. "/missing")
    local log = waitFor(test, 5)
    test.match(log[4], "404 text/plain: Not Found", "the missing page")

    -- the server answers TLS's greeting with plain HTTP, so the request fails in its handshake; web's mbedTLS names SSL in the error
    fetch(test, "https://127.0.0.1:" .. port .. "/")
    log = waitFor(test, 7)
    test.match(log[6]:match("^Failed: .*SSL") ~= nil, true, "the HTTPS request: " .. tostring(log[6]))

    -- a message typed before the connection is open waits, and goes once it is
    local ws = "ws://127.0.0.1:" .. port .. "/echo"
    fetch(test, ws)
    fetch(test, "early")
    log = waitFor(test, 11)
    test.match({ log[8], log[9], log[10], log[11] }, { "Connecting to " .. ws, "Connected to " .. ws, "Echo (text): Hello from the echo server", "Echo (text): early" }, "the connection")

    -- a long message comes back in many frames of the network, as one message
    local long = ("0123456789"):rep(1000)
    fetch(test, long)
    log = waitFor(test, 12)
    test.match(log[12], "Echo (text): " .. long, "the long message")

    fetch(test, "bye")
    log = waitFor(test, 13)
    test.match(log[13], "Closed: The server closed the connection", "the closed connection")

    -- a redirect is followed to HTTPS, and not from it
    fetch(test, secure .. "/")
    log = waitFor(test, 15)
    test.match(log[14], "200 text/plain: Hello from OpenECS", "a page over HTTPS")
    fetch(test, base .. "/safer")
    log = waitFor(test, 17)
    test.match(log[16], "200 text/plain: A plain page", "a page that moved to HTTPS")
    fetch(test, secure .. "/unsafe")
    log = waitFor(test, 19)
    test.match(log[18]:match("^Failed: .*redirect") ~= nil, true, "a page that moved from HTTPS to HTTP: " .. tostring(log[18]))
  end,
}
