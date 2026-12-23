-- A worker's script that fails in a module of the plugin's folder, which its require finds as the plugin's own does. The error names the module's
-- file by the plugin and its path in the plugin's folder.

local steps = require("parts.steps")

steps.fail()
