-- Run in Studio's edit mode: uploads the models of one file (a hero, Arena, Grounds, or Pictures: the signs of the
-- interface) to the signed-in account and
-- notes every new id in ServerStorage.OathsteelUpload.<Name>, so that nothing is uploaded twice.
-- A place whose models are uploaded does not need the Mesh / Image APIs.
-- It is a module: put it in a ModuleScript and call require(it)({ "Wukong" }); shared.oathUpload tells how far it is.
return function(NAMES, ONLY) -- ONLY: a part to try alone
local AS, SS, ES = game:GetService("AssetService"), game:GetService("ServerStorage"), game:GetService("EncodingService")
local S = { state = "working", done = 0, new = 0 }
shared.oathUpload = S

local book = SS:FindFirstChild("OathsteelUpload") or Instance.new("Folder")
book.Name, book.Parent = "OathsteelUpload", SS

-- a copy is required, because Studio remembers modules it has already run
local root = game:GetService("ReplicatedStorage").Oathsteel
local copy = root:Clone()
copy.Name, copy.Parent = "OathsteelCopy", SS
local Models, Codec = require(copy.Client.Models), require(copy.Shared.ArtCodec)
local Tools = Models.Tools
Models.Budget = 0.012

local function send(object, kind, name)
	local last
	for try = 1, 5 do
		local ok, result, id = pcall(AS.CreateAssetAsync, AS, object, kind, { Name = name, Description = "OATHSTEEL game model" })
		if ok and result == Enum.CreateAssetResult.Success and id then return id end
		last = tostring(result) .. " " .. tostring(id)
		S.trouble = name .. ": " .. last
		if last:find("Permission") or last:find("odera") then break end -- asking again would not help
		task.wait(4 * try)
	end
	error(name .. ": " .. last, 0)
end

local function pictures()
	local note = book:FindFirstChild("Pictures") or Instance.new("Configuration")
	note.Name, note.Parent = "Pictures", book
	local unpack = require(copy.Client.Sprites).unpack
	for k, p in require(copy.Shared.Pictures) do
		if not note:GetAttribute(k) then
			S.now = "Pictures " .. k
			local size = Vector2.new(p.w, p.h)
			local image = AS:CreateEditableImage({ Size = size })
			image:WritePixelsBuffer(Vector2.zero, size, unpack(p))
			local ok, id = pcall(send, image, Enum.AssetType.Image, "Oathsteel sign " .. k)
			image:Destroy()
			if not ok then error(id, 0) end
			note:SetAttribute(k, tostring(id))
			S.new += 1
		end
	end
	S.done += 1
end

local function file(name)
	if name == "Pictures" then return pictures() end
	local set, text = SS.OathsteelArt[name], {}
	for i = 1, #set:GetChildren() do text[i] = set[tostring(i)].Value end
	local data = ES:Base64Decode(buffer.fromstring(table.concat(text)))
	local json, at = Codec.open(data)
	local head = game:GetService("HttpService"):JSONDecode(json)
	local note = book:FindFirstChild(name) or Instance.new("Configuration")
	note.Name, note.Parent = name, book
	if note:GetAttribute("Sum") ~= set:GetAttribute("Sum") then
		for k in note:GetAttributes() do note:SetAttribute(k, nil) end
		note:SetAttribute("Sum", set:GetAttribute("Sum"))
	end
	local colours = {}
	for i, h in head.hues or {} do
		for l = 0, 31 do
			local v = l / 24
			colours[(i - 1) * 32 + l] = Color3.new(math.min(h[1] * v, 1), math.min(h[2] * v, 1), math.min(h[3] * v, 1))
		end
	end
	local keys = {}
	for k in head.parts do keys[#keys + 1] = k end
	table.sort(keys)
	for _, k in keys do
		if not note:GetAttribute(k) and (not ONLY or ONLY == k) then
			local info = head.parts[k]
			local piece = buffer.create(info.size)
			buffer.copy(piece, 0, data, at + info.at, info.size)
			local raw = Tools.unzip(piece, info)
			S.now = name .. " " .. k
			local object, kind
			if info.kind == "mesh" then
				local m = Codec.mesh(raw, info, Tools.rest)
				local bones
				if k == "mesh" and head.bones then
					bones = {}
					for j, b in head.bones do bones[j] = { b.name, CFrame.new(table.unpack(b.cf)) } end
				end
				object, kind = Tools.shape(m, m.corners, (m.lo + m.hi) / 2, bones, head.hues and colours), Enum.AssetType.Mesh
				note:SetAttribute(k .. "_mid", (m.lo + m.hi) / 2)
				note:SetAttribute(k .. "_size", m.hi - m.lo)
			else
				local rgba, w, h = Codec.picture(raw, info, Tools.rest, false)
				object, kind = AS:CreateEditableImage({ Size = Vector2.new(w, h) }), Enum.AssetType.Image
				object:WritePixelsBuffer(Vector2.zero, Vector2.new(w, h), rgba)
			end
			local ok, id = pcall(send, object, kind, "Oathsteel " .. name .. " " .. k)
			object:Destroy()
			if not ok then error(id, 0) end
			note:SetAttribute(k, tostring(id))
			S.new += 1
		end
	end
	S.done += 1
end

task.spawn(function()
	local ok, err = pcall(function() for _, n in NAMES do file(n) end end)
	copy:Destroy()
	S.state, S.err = ok and "done" or "failed", not ok and tostring(err) or nil
	print("Oathsteel upload:", S.state, S.new, S.err or "")
end)
return S.state
end
