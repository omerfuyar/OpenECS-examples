-- a typed line goes to the server, which sends it back in capitals; a line that starts with /udp goes and comes back in datagrams

-- waits until the log ends with a line, and gives the log
local function waitFor(test, line)
  return test.waitUntil(function()
    local log = test.session().pluginState.echo.state.log
    return log[#log] == line and log
  end, 5, "the line " .. line)
end

return {
  preset = "preset.lua",
  run = function(test)
    local function state()
      return test.session().pluginState.echo.state
    end

    -- the connection is made in the background, while the test waits
    test.waitUntil(function() return state().connected end, 5, "the connection")
    test.text("hello")
    test.key("Return")
    test.match(waitFor(test, "< HELLO"), { "Listening on port 47200", "> hello", "< HELLO" })

    test.text("/udp hi")
    test.key("Return")
    test.match(waitFor(test, "< udp HI"), { "Listening on port 47200", "> hello", "< HELLO", "> udp hi", "< udp HI" })

    -- the TLS connection to the plain server fails its handshake
    test.waitUntil(function() return state().tls == -1 end, 5, "the TLS connection's failure")
    test.match(state().tlsError:find("TLS handshake failed", 1, true) ~= nil, true, "the TLS connection's error")

    -- the TLS server, whose certificate the client trusts, sends back in capitals what the client sent
    test.waitUntil(function() return state().secure == "SECRET" end, 5, "the TLS server's answer")

    -- the server on 127.0.0.1 took a free port from 49152 to 65535, which port told, and the client reached it there
    test.match(state().localPort >= 49152 and state().localPort <= 65535, true, "the free port")
    test.waitUntil(function() return state().localAnswer == "local" end, 5, "the local server's answer")
    -- the watched client took the answer when it arrived, as the timer no longer reads it
    test.match(state().localTold >= 1, true, "the watch told that the answer arrived")

    -- each small message arrives on its own, as net sends each write at once: of the 40 after the 20th, about 10 arrivals came when each
    -- waited for the last to be acknowledged, and 40 with each sent at once
    test.waitUntil(function() return state().quietGot == 60 end, 5, "every small message")
    test.match(state().quietTold >= 25, true, "they arrived one by one: " .. state().quietTold .. " arrivals of 40")
    test.match(type(state().badHost) == "string" and state().badHost ~= "", true, "why a host that does not resolve cannot listen")

    -- the plugin follows a server of the test's: the function that watches the connection holds it, and net holds that function
    local server = test.call("net.listen", "127.0.0.1", 0)
    test.call("echo.follow", server:port())
    local followed = test.waitUntil(function() return server:accept() end, 5, "the plugin's connection to the test's server")
    test.waitUntil(function() return followed:send("news") end, 5, "the test's server sends")
    waitFor(test, "< news")

    -- a plugin that stops lets its connections and servers go at once (OpenECS DESIGN 9.10), so when it is reloaded, as after each change of its
    -- files, it listens on the same port again, and a line comes back as before
    test.setSetting("ecs.reloadPlugins", true)
    test.call("ecs.panel.reloadPlugin")
    test.wait()
    test.waitUntil(function() return state().connected end, 5, "the connection after a reload")
    test.text("again")
    test.key("Return")
    test.match(waitFor(test, "< AGAIN"), { "Listening on port 47200", "> again", "< AGAIN" }, "the log after a reload")
    -- so does the watched connection, as the function that held it went with the plugin; a read tells the other side of the close
    test.waitUntil(function()
      followed:receive(1)
      return followed:status() == -1
    end, 5, "the watched connection closes with its plugin")
  end,
}
