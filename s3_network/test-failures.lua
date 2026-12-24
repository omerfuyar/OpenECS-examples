-- a connection that fails says why, and keeps saying it: one that nobody answers, one that the other side closed, and one whose certificate is
-- refused; so does a TLS server with the wrong files

return {
  preset = "preset-failures.lua",
  run = function(test)
    local function state()
      return test.panel(1).test
    end

    -- Windows tries a port where nobody listens for some seconds
    test.waitUntil(function() return state().count == 9 end, 20, "every failure")
    local said = state().said

    local function says(case, pattern)
      assert(said[case]:find(pattern), case .. " says: " .. said[case])
    end

    -- the last words of a server that closes arrive before its close, and the watch is told of both
    test.match(state().words, "goodbye", "the last words of a server that closed")
    test.match(state().told >= 2, true, "the watch was told of the words and of the close")
    says("a server that closed", "^The other side closed the connection%.$")
    says("a line sent after it", "^The other side closed the connection%.$")

    says("a port where nobody listens", "^Cannot connect: .")
    says("a certificate that nobody trusts", "^The TLS handshake failed: the certificate is refused, as it is not trusted$")
    says("a certificate for another host", "^The TLS handshake failed: the certificate is refused, as it is for another host$")

    says("a server without its certificate", "^The certificate '.*missing%.pem' cannot be read%.$")
    says("a server without its key", "^The key '.*missing%.pem' cannot be read%.$")
    says("a server with another key", "^The key '.*other%-key%.pem' is not the one of the certificate '.*certificate%.pem'%.$")
    says("certificates that are not there", "^The certificates of '.*missing%.pem' cannot be read%.$")
    test.match(test.errors(), {}, "the errors")
  end,
}
