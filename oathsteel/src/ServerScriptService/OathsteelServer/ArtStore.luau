--!strict
-- OATHSTEEL: hands the model files out in pieces, to clients whose place has no uploaded meshes: one file
-- for each hero, one for the arena and one for the other maps. A file is stored as text in ServerStorage.OathsteelArt.<Name>.1, 2, 3 ...
local ServerStorage = game:GetService("ServerStorage")
local EncodingService = game:GetService("EncodingService")
local HttpService = game:GetService("HttpService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Oathsteel"):WaitForChild("Shared")
local Heroes = require(Shared.Heroes) :: any
local Codec = require(Shared.ArtCodec) :: any
local Guard = require(script.Parent.Guard) :: any

local ArtStore = {}
type File = { data: buffer, at: number, head: any }
local files: { [string]: File | false } = {}
local LARGEST = 131072

local function open(hero: string): File | false
	local art = ServerStorage:FindFirstChild("OathsteelArt")
	local set = art and art:FindFirstChild(hero)
	if not set then return false end
	local text = {}
	for i = 1, #set:GetChildren() do
		local piece = set:FindFirstChild(tostring(i))
		if not piece then return false end
		text[i] = (piece :: StringValue).Value
	end
	local data = EncodingService:Base64Decode(buffer.fromstring(table.concat(text)))
	local json, at = Codec.open(data)
	return { data = data, at = at, head = HttpService:JSONDecode(json) }
end

-- what a client gets: the list of contents, then stretches of the file. nil: there is no such thing;
-- false: too many requests, ask again in a moment
function ArtStore.answer(player: Player, hero: unknown, at: unknown, size: unknown): any
	if type(hero) ~= "string" or not (Heroes.ById[hero] or hero == "Arena" or hero == "Grounds") then return nil end
	if not Guard.allow(player, "art", 64, 32) then return false end
	local f = files[hero]
	if f == nil then
		local ok, made = pcall(open, hero)
		if not ok then warn("[Oathsteel] the model file " .. hero .. " cannot be read: " .. tostring(made)) end
		f = ok and made or false
		files[hero] = f
	end
	if not f then return nil end
	if at == nil then return f.head end
	if type(at) ~= "number" or type(size) ~= "number" or at % 1 ~= 0 or size % 1 ~= 0 then return nil end
	if at < 0 or size < 1 or size > LARGEST or f.at + at + size > buffer.len(f.data) then return nil end
	local out = buffer.create(size)
	buffer.copy(out, 0, f.data, f.at + at, size)
	return out
end

return ArtStore
