-- Render the patched upstream template with a minimal EDCB request environment.
local files = {}
local html
local env = {
  dofile = function() end, Response = function() return '' end,
  CreateContentBuilder = function()
    return {
      Append = function(_, text) html = html .. text end,
      Finish = function() end, Pop = function() end
    }
  end,
  mg = {script_name = '/E3/index.html', write = function() end,
        md5 = function(data) return data end},
  edcb = {io = {open = function(path, mode)
    assert(mode == 'rb')
    if files[path] then
      return {read = function() return files[path] end, close = function() end}
    end
  end}}
}
setmetatable(env, {__index = function() return 'version' end})
local source = assert(io.open(arg[1])):read("*a")
local head = assert(source:match("^.-</head>"))
local render = assert(load(head .. "]=])", "E3 head", "t", env))
local function check(js, css)
  files['/E3/custom/custom.js'] = js
  files['/E3/custom/custom.css'] = css
  html = ''
  render()
  local alpine = assert(html:find('src="js/alpine.min.js', 1, true))
  local function verify(ext, value, template)
    local _, n = html:gsub('custom/custom%.' .. ext, '')
    assert(n == (value and 1 or 0))
    if value then assert(html:find(template:format(value), 1, true) < alpine) end
  end
  verify('js', js, '<script src="custom/custom.js?v=%s" defer></script>')
  verify('css', css, '<link rel="stylesheet" href="custom/custom.css?v=%s">')
end
check()
check('a')
check(nil, 'b')
check('a', 'b')
check('c', 'd')
check()
