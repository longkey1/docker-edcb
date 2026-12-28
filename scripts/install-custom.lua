local path = assert(arg[1])
local input = assert(io.open(path, 'rb'))
local page = input:read('*a')
input:close()

local anchor = [==[  <script src="js/alpine.min.js?ver=]=]..alpine..[=[" defer></script>
</head>]==]
local pos = assert(page:find(anchor, 1, true), 'E3 Alpine loader changed')
local _, count = page:gsub('js/alpine%.min%.js', '')
assert(count == 1 and not page:find('custom/custom.', 1, true), 'Unexpected E3 layout')

local loader = [==[]=])
local function customAsset(name, format)
  local url = 'custom/custom.' .. name
  local file = edcb.io.open(mg.script_name:gsub('[^/]*$', '') .. url, 'rb')
  if not file then return end
  local data = file:read('*a')
  file:close()
  if data then
    ct:Append(format:format(url .. '?v=' .. mg.md5(data)) .. '\n')
  end
end
customAsset('css', '  <link rel="stylesheet" href="%s">')
customAsset('js', '  <script src="%s" defer></script>')
ct:Append([=[]==]
local result = page:sub(1, pos-1) .. loader .. page:sub(pos)
assert(load(result, path))
local output = assert(io.open(path, 'wb'))
assert(output:write(result))
assert(output:close())
