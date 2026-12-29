local _env = {}
_env.__root = nil
_env.__cache = {
  url = {}
}
_env.__config = {
  debug = true,
  prefix_path = "."
}

setmetatable(_env, {
    __index = function(self: any, k: any): any
        return _env.__folder[k]
    end,
    __call = function(self: any, name: string, configs: table?): any
        if configs then
            if configs.debug ~= nil then
                _env.__config.debug = configs.debug
            end
            if configs.prefix_path ~= nil then
                _env.__config.prefix_path = configs.prefix_path
            end
        end
        return _env.__folder.create(name)
    end
})

local http = game:GetService("HttpService")
local env_ = getgenv()

local function log(pst: string?, ...: any): any
    if not _env.__config.debug then return nil end
    local presets = {
        ["v"] = "ValueError: ",
        ["t"] = "TypeError: ",
        ["p"] = "ParameterError: ",
        ["f"] = "FileError: ",
        ["e"] = "EncodeError: ",
        ["u"] = "UndefinedError: ",
        ["s"] = "UnsupportedError: "
    }

    pst = pst or nil 
    if not pst then return end 
    local args = {...}
    local msg = #args > 0 and table.concat(args, " ") or "'msg' #2 parameter was not provided."
    if not (makefolder and isfolder and writefile and isfile and appendfile) then
        return warn(presets["s"], "your executor is not supported.")
    end

    if not isfolder("Logs") then
        makefolder("Logs")
    end

    if not isfile("Logs/logs.txt") then
        writefile("Logs/logs.txt", "--execution logs")
    end

    local date_hour = DateTime.now()
    local time = date_hour:FormatLocalTime("MM/DD/YY|HH:mm:ss", "en-us")
    local complete_msg = `{time} {(script and script.Name or "AppModule")}: {presets[pst]}{msg}\n`
    appendfile("Logs/logs.txt", complete_msg)
    warn(complete_msg)
  return nil
end

local function clearReference(node: any): boolean
    if not (node and node.Children) then return false, log("v", "'node' & 'Children' is nil.") end
    for _, child in ipairs(node.Children) do
        clearReference(child)
        child.Parent = nil
        child.Exist = isfolder(child.Path)
        if child.Children then child.Children = {} end
    end
    node.Children = {}
    return true
end

local utils = {}

utils.toPath = function(arg1: any, arg2: string): any
    if not (arg1 and arg2) then return log("p", "parameters was not provided.") end
    if type(arg1) == "table" and type(arg2) == "string" then
        return `{arg1.Path}/{arg2}`
    end
    if type(arg1) == "string" and type(arg2) == "string" then
        return arg1 ..arg2
    end
end

utils.find = function(parent: any, dir: string): any
    if not parent or not dir then return log("p", "parameter was not provided.") end
    if not parent.Children then return log("v", "'parent.Children' is nil.") end
    for i, child in ipairs(parent.Children) do
        if child.Name == dir then
            return child, i
        end
    end
    return nil
end

utils.listChildren = function(parent: any, useTable: boolean): any
    if not listfiles then return log("s", "function 'listfiles' doesn't exist in your executor.") end
    if not parent then return log("p", "'parent' #1 parameter was not provided.") end
    if useTable then
        return parent.Children
    else
         return listfiles(parent.Path)
    end
end

utils.run = function(src: string): any
    if not src then return nil end
    local fn, compileErr = loadstring(src)
    if not fn then
        return log("u", "Failed to compile chunk.", tostring(compileErr))
    end
    local ok, result = pcall(fn)
    if not ok then
        return log("u", "Failed to execute chunk.", tostring(result))
    end
    return result
end

utils.resolvePath = function(path: string): any
    local node = _env.__root
    local parts = string.split(path, "/")
    for _, part in ipairs(parts) do
        node = utils.find(node, part)
        if not node then return nil end
    end
    return node
end

local _file = {}
_env.__file = _file
_file.__type = "file"
_file.__index = function(self: any, k: any): any
    local raw = rawget(self, k)
    if raw and raw ~= nil then return raw end
    return _env.__file[k]
end

function _file.read(self: any): any
    if not self.Exist then return false, log("f", `{self.Name} file doesn't exist.`) end
    return readfile(self.Path)
end

function _file.edit(self: any, content: string | table): boolean
    if not self.Exist then return false, log("v", "this file doesn't exist") end
    if not content or content == nil then return log("p", "'content' #1 parameter was not provided.") end

    local _con = content
    if type(content) == "table" then
        local ok, res = pcall(function()
            return http:JSONEncode(content)
        end)
       if not ok then return log("u", "failed while trying to encode table.", res) end
       _con = res
    end
    self.Content = _con or self.Content
    writefile(self.Path, self.Content)
    return true
end

function _file.append(self: any, content: any): boolean
    if not self.Exist then return false, log("v", "this file doesn't exist") end
    if content == nil then return false, log("p", "'content' #1 parameter was not provided.") end
    self.Content ..= tostring(content)
    appendfile(self.Path, content)
    return true
end

function _file.delete(self: any): any
    if not delfile then return log("s", "function 'delfile' doesn't exist in your executor.") end
    if not isfile(self.Path) then return false end

    local file, index = utils.find(self.Parent, self.Name)
    delfile(self.Path)
    log(nil, "deleting" ..self.Name, self.__type)
    table.remove(self.Parent.Children, index)
    self.Exist = isfile(self.Path)
    self.Parent = nil
    self = nil
    return true
end

function _file.toJSON(self: any, edit: boolean): any
    if not self then return log("v", "'self' is nil.") end
    if type(self.Content) ~= "table" then return log("t", "'Content' doesn't a table.") end
    local ok, res = pcall(function()
        return http:JSONEncode(self.Content)
    end)
    if not ok then return log("u", tostring(res)) end
    if edit then
        self:edit(res)
    end
    return tostring(res)
end

function _file.fromJSON(self: any, edit: boolean): any
    if not self then return log("v", "'self' is nil.") end
    local ok, res = pcall(function()
        return http:JSONDecode(self.Content)
    end)
    if not ok then return log("u", tostring(res)) end
    if edit then
        self:edit(tostring(res))
    end
    return tostring(res)
end

local _folder = {}
_env.__folder = _folder
_folder.__type = "folder"
_folder.__index = function(self: any, k: any): any
    local raw = rawget(self, k)
    if raw and raw ~= nil then return raw end
    if _env.__folder[k] then return _env.__folder[k] end
    if rawget(self, "Children") then
        for _, child in ipairs(rawget(self, "Children")) do
            if child.Name == k then
                return child
            end
        end
    end
end

function _folder.create(name: string): any
    if not name or name == "" then return log("p", "'name' #1 parameter was not provided.") end
    if _env.__root and _env.__root.Name == name then return _env.__root end

    local root = setmetatable({}, _folder)
    root.Name = name
    root.Parent = nil
    root.Level = 1
    root.Path = name
    root.Exist = isfolder(root.Path)
    root.Children = {}

    if root.Exist then
        root:mkdirs(utils.listChildren(root))
    end

    if not root.Exist then
        makefolder(root.Path)
    end

    _env.__root = root
    return root
end

function _folder.mkdir(self: any, name: string): any
    if not name or name == "" then return log("p", "'name' #1 parameter was not provided.") end
    local path = utils.toPath(self, name)
    if not path then return log("v", "'path' is nil.") end
    local level = self.Level + 1

    local folder = setmetatable({}, _folder)
    folder.Name = name
    folder.Parent = self
    folder.Level = level
    folder.Path = path
    folder.Exist = isfolder(folder.Path)
    folder.Children = {}
    table.insert(self.Children, folder)

    if folder.Exist then
        folder:mkdirs(utils.listChildren(folder))
    else
        makefolder(folder.Path)
    end

    return folder
end

function _folder.wrfile(self: any, name: string, content: string?): any
    if not name or name == "" then return log("p", "'name' #1 parameter was not provided.") end
    if self.__type == "file" then return log("t", "Invalid parent.") end
    local path = utils.toPath(self, name)

    local file = setmetatable({}, _file)
    file.Name = name
    file.Parent = self
    file.Path = path
    file.Exist = isfile(file.Path)

    if file.Exist then
        local ok, data = pcall(readfile, path)
        file.Content = ok and data or (content or "print(\"hello, world!\")")
    else
        file.Content = content or "print(\"hello, world!\")"
        writefile(file.Path, file.Content)
        file.Exist = true
    end
    table.insert(self.Children, file)
    return file
end

function _folder.regfile(self: any, name: string): any
    if not name or name == "" then return log("p", "'name' #1 parameter was not provided.") end
    local path = utils.toPath(self, name)
    if not path then return log("v", "'path' is nil.") end

    local existing = utils.find(self, name)
    if existing then return existing end

    local file = setmetatable({}, _file)
    file.Name = name
    file.Parent = self
    file.Path = path
    file.Exist = isfile(path)
    file.Content = ""

    if file.Exist then
        local ok, data = pcall(readfile, path)
        file.Content = ok and data or ""
    end

    table.insert(self.Children, file)
    return file
end

function _folder.mkdirs(self: any, paths: {string}): any
    if not paths then return log("p", "'paths' #1 parameter was not provided.") end
    if type(paths) ~= "table" then return log("t", "'paths' isn't a table.") end

    local prefix = self.Path .. "/"
    local lastNode: any = self
    for _, path in ipairs(paths) do
        if type(path) == "string" then
            local rel = (path:gsub("\\", "/"))
            if rel:sub(1, #prefix) == prefix then
                rel = rel:sub(#prefix + 1)
            end

            local parts = {}
            for _, p in ipairs(string.split(rel, "/")) do
                if p ~= "" then table.insert(parts, p) end
            end

            local node: any = self
            for i, part in ipairs(parts) do
                local found: any = utils.find(node, part)
                if not found then
                    if i == #parts and isfile(utils.toPath(node, part)) then
                        found = node:regfile(part)
                        log(nil, `making {part} file.`)
                    else
                        found = node:mkdir(part)
                        log(nil, `making {part} folder.`)
                    end
                    if not found then return log("v", "'found' is nil.") end
                end
                node = found
            end
            lastNode = node
        end
    end
    return lastNode
end

function _folder.delete(self: any): boolean
    if not (delfolder and isfolder) then return false, log("s", "function 'delfolder' doesn't exist in your executor.") end
    if not self then return false end

    local parent, name, path = self.Parent, self.Name, self.Path
    log(nil, "deleting" ..name, self.__type)
    if isfolder(path) then
        delfolder(path)
    end

    if parent and parent.Children then
        local _, index = utils.find(parent, name)
        if not index then return false end
        table.remove(parent.Children, index)
    end

    if _env.__root == self then
        _env.__root = nil
    end

    clearReference(self)
    self.Parent = nil
    self.Exist = isfolder(self.Path)
    return true
end

env_._env = _env 
env_.import = function(...: any): any
    local _root = _env.__root
    if not _root then
        return log("v", "no root folder created yet; call _env(name) first.")
    end

    local args = {...}
    local url, path, name

    for _, arg in ipairs(args) do
        if type(arg) == "string" then
            if arg:match("^https?://") then
                url = arg
            elseif arg:find("/") or arg:find("\\") then
                path = arg
            else
                name = arg
            end
        else
             path = arg
        end
    end

    if url and path and name then
        local ok, res = pcall(function()
            return http:HttpGet(url)
        end)
        if not ok then return log("u", "Failed to download code from URL.", res) end
        local dir = type(path) == "string" and _root:mkdirs({path}) or path
        dir:wrfile(name, res)
        return utils.run(res)
    elseif path and name then
        local dir = type(path) == "string" and utils.resolvePath(path) or path
        if not dir then return nil end
        return dir:read()
    elseif path then
        local dir = type(path) == "string" and utils.resolvePath(path) or path
        if not dir then return nil end
        return dir:read()
    elseif url then
        if _env.__cache.url[url] then return _env.__cache.url[url] end
        local ok, res = pcall(function()
            return http:HttpGet(url)
        end)
        if not ok then return log("u", "Failed to download code from URL.", res) end
        _env.__cache.url[url] = res
        return res
    end
end

local a = _env("Nightfall")