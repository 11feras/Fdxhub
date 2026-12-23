--!native
-- OATHSTEEL pictures: turns the packed pictures of Shared/Pictures into images for the interface.
-- They are painted on the device itself, unless the place has uploaded ones. Where a device or a place does not
-- allow that, image() returns nil and the caller draws the same thing from plain frames.
local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")
local Root = script.Parent.Parent
local Pictures = require(Root.Shared.Pictures)
local Sprites = {}
local made = {}
local shown = {} -- [picture] = the labels that show it

local function unpack(p)
	local raw = EncodingService:DecompressBuffer(EncodingService:Base64Decode(buffer.fromstring(p.data)), Enum.CompressionAlgorithm.Zstd)
	local n = p.w * p.h
	local out = buffer.create(n * 4)
	for c = 0, 3 do
		-- grey pictures keep one plane for all three colours and one for alpha
		local at = (p.planes == 4 and c or c == 3 and 1 or 0) * n
		for y = 0, p.h - 1 do
			local v = 0
			for i = y * p.w, (y + 1) * p.w - 1 do
				v = (v + buffer.readu8(raw, at + i)) % 256
				buffer.writeu8(out, i * 4 + c, v)
			end
		end
	end
	return out
end
Sprites.unpack = unpack -- for tools/upload.luau

-- A device holds only a few editable pictures and meshes, so each of ours becomes fixed content soon after it was
-- painted, and the labels that already show it change over. Where that is not possible the editable one stays.
local function settle(name, image, content)
	local ok, new = pcall(function()
		local result, c = AssetService:CreateDataModelContentAsync(content)
		return result == Enum.CreateContentResult.Success and c
	end)
	if not ok or not new or made[name] ~= content then return end
	made[name] = new
	for l in shown[name] or {} do l.ImageContent = new end
	image:Destroy()
end

local function content(name)
	if made[name] ~= nil then return made[name] end
	-- uploaded ones need no painting
	local own = Root:FindFirstChild("Models")
	own = own and own:FindFirstChild("Pictures")
	own = own and own:GetAttribute(name)
	if own then
		made[name] = Content.fromUri(own)
		return made[name]
	end
	local image
	local ok, c = pcall(function()
		local p = Pictures[name]
		local size = Vector2.new(p.w, p.h)
		image = AssetService:CreateEditableImage({ Size = size })
		image:WritePixelsBuffer(Vector2.zero, size, unpack(p))
		return Content.fromObject(image)
	end)
	made[name] = ok and c or false
	if ok then task.spawn(settle, name, image, c) end
	return made[name]
end

-- paints them all ahead of time, one after the other
function Sprites.warm()
	for name in Pictures do
		local c = content(name)
		if not c then return end
		local stop = os.clock() + 2
		repeat task.wait() until made[name] ~= c or os.clock() > stop or c.SourceType == Enum.ContentSourceType.Uri
	end
end

-- an ImageLabel with one of our pictures, or nil when pictures cannot be made here
function Sprites.image(name, props)
	local content = content(name)
	if not content then return nil end
	local l = Instance.new("ImageLabel")
	l.BackgroundTransparency, l.BorderSizePixel = 1, 0
	local ok = pcall(function() l.ImageContent = content end)
	if not ok then
		made[name] = false
		l:Destroy()
		return nil
	end
	l:SetAttribute("Pic", name)
	shown[name] = shown[name] or setmetatable({}, { __mode = "k" })
	shown[name][l] = true
	local parent = props.Parent
	for k, v in props do if k ~= "Parent" then l[k] = v end end
	l.Parent = parent
	return l
end

return Sprites
