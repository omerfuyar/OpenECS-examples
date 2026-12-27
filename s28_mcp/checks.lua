-- What the tests share: an agent that starts OpenECS to serve a preset, writes to it and reads its answers.

local checks = {}

local VERSION = "2026-07-28"
local PREFIX = "io.modelcontextprotocol/"

-- starts a tool with a preset of the example, and gives the agent that talks to it
function checks.start(test, preset)
  local folder = test.call("fs.folder", "executable")
  local program = folder .. (jit.os == "Windows" and "OpenECS.exe" or "OpenECS")
  local tool = assert(test.call("process.start", { program, "--fresh", "--preset", preset, "--call", "mcp.serve" }, folder .. "examples/s28_mcp/", {}))
  local agent = { output = "", errors = "", lines = {}, id = 0 }

  -- what each request of the newer form says beside its parameters
  agent.meta = { [PREFIX .. "protocolVersion"] = VERSION, [PREFIX .. "clientCapabilities"] = {}, [PREFIX .. "clientInfo"] = { name = "test", version = "1" } }

  -- takes what the tool wrote: whole lines, each a message
  local function read()
    agent.output ..= test.call("process.read", tool)
    agent.errors ..= test.call("process.readErrors", tool)
    agent.output = agent.output:gsub("([^\n]*)\n", function(line)
      agent.lines[#agent.lines + 1] = line
      return ""
    end)
  end

  function agent.write(text)
    assert(test.call("process.write", tool, text))
  end

  -- waits for the tool's next message
  function agent.read()
    test.waitUntil(function()
      read()
      return #agent.lines > 0
    end, 30, "an answer of the tool")
    -- the message as it is written, which tells a null from what is left out
    agent.last = table.remove(agent.lines, 1)
    return (assert(test.call("parse.json.read", agent.last)))
  end

  -- sends a request, and gives its answer: the result, or the error; the protocol's fields that every answer has are checked, and left out
  function agent.ask(method, parameters)
    agent.id += 1
    local params = { _meta = agent.meta }

    for name, value in pairs(parameters or {}) do
      params[name] = value
    end

    agent.write(assert(test.call("parse.json.write", { jsonrpc = "2.0", id = agent.id, method = method, params = params }, false)) .. "\n")
    local answer = agent.read()
    test.match({ answer.jsonrpc, answer.id }, { "2.0", agent.id }, "the answer of " .. method)

    if answer.result then
      test.match(answer.result, { resultType = "complete", _meta = { [PREFIX .. "serverInfo"] = { version = "0.1.0" } } }, "the result of " .. method)
      answer.result.resultType, answer.result._meta = nil, nil
    end

    return answer.result, answer.error
  end

  -- calls a tool, and gives its result, whose first content is a text in most
  function agent.call(name, arguments)
    return assert(agent.ask("tools/call", { name = name, arguments = arguments }))
  end

  -- waits for the program's end, and gives its exit code and what it wrote to its errors
  function agent.finish(closes)
    if closes then
      test.call("process.closeInput", tool)
    end

    local code

    test.waitUntil(function()
      local exited, status = test.call("process.exited", tool)
      read()
      code = status
      return exited
    end, 30, "the end of the tool")
    test.match(agent.output, "", "a last line without its end")
    return code, agent.errors
  end

  return agent
end

return checks
