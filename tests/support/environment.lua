local host = _G
local env = setmetatable({}, {__index = host})
env._G = env
env.loadfile = function(path)
    local chunk, err = host.loadfile(path)
    if chunk then setfenv(chunk, env) end
    return chunk, err
end
return env
