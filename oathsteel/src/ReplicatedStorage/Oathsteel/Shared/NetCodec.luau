--!strict
-- OATHSTEEL: compact snapshots. 25 bytes per fighter, so a full 4v4 with its zones and soldiers stays
-- far below the 1000 byte limit of an UnreliableRemoteEvent.
local NetCodec = {}

local HEAD, ROW = 7, 25
local ZONES, SEAT, MAN = 11, 3, 5 -- Dominion: points and zones, then per seat, then per soldier
local pi = math.pi

export type Row = {
	slot: number, x: number, z: number, yaw: number, hp: number, sta: number, wrath: number,
	guard: number, st: number, t: number, len: number, seq: number, move: number, dir: number, stance: number,
	stacks: number, target: number, wind: number, ub: boolean, armored: boolean, winded: boolean, raging: boolean, running: boolean, bleeding: boolean, burning: boolean, exec: boolean,
	ack: number, -- the last intent of this fighter the server had handled
	fell: boolean, shield: number, haste: boolean, weak: boolean, bold: boolean, safe: boolean, mending: boolean, executed: boolean, caught: boolean,
}
export type Man = { id: number, team: number, x: number, z: number, yaw: number, st: number }
export type Field = {
	score: { number }, breaking: { boolean }, zones: { { owner: number, cap: number, contested: boolean, boosted: boolean } },
	wait: { number }, -- seconds until a seat comes back; 0 = standing
	renown: { number }, men: { Man }?,
}

local function flag(v: any, bit: number): number
	return if v then bit else 0
end
local function u8(n: number): number
	return math.clamp(math.floor(n + 0.5), 0, 255)
end

local function signed(n: number): number
	return math.clamp(math.floor(n + 0.5), -127, 127)
end

-- fighters: array of sim fighters in slot order; slots: id -> slot; dom: the Dominion rules, if they
-- run; men: with its soldiers
function NetCodec.pack(sim: any, fighters: { any }, slots: { [any]: number }, time: number, dom: any?, men: boolean?): buffer
	local size = HEAD + ROW * #fighters
	local list = if dom and men then dom.soldiers else nil
	local b = buffer.create(size + (if dom then ZONES + SEAT * #fighters + 1 + (if list then MAN * #list else 0) else 0))
	buffer.writeu8(b, 5, if dom then 1 else 0)
	buffer.writef32(b, 0, time)
	buffer.writeu8(b, 4, #fighters)
	for i, f in fighters do
		local o = HEAD + (i - 1) * ROW
		buffer.writeu8(b, o, slots[f.id])
		buffer.writei16(b, o + 1, math.clamp(math.floor(f.x * 100 + 0.5), -32768, 32767))
		buffer.writei16(b, o + 3, math.clamp(math.floor(f.z * 100 + 0.5), -32768, 32767))
		buffer.writei16(b, o + 5, math.floor(f.yaw / pi * 32000))
		buffer.writeu8(b, o + 7, u8(f.hp))
		buffer.writeu8(b, o + 8, u8(f.sta))
		buffer.writeu8(b, o + 9, u8(f.wrathT > 0 and f.wrathT / 8 * 100 or f.wrath))
		buffer.writeu8(b, o + 10, f.guard + f.st * 4)
		buffer.writeu16(b, o + 11, math.clamp(math.floor(f.t * 1000), 0, 65535))
		buffer.writeu16(b, o + 13, math.clamp(math.floor(f.len * 1000), 0, 65535))
		buffer.writeu8(b, o + 15, f.seq)
		buffer.writeu8(b, o + 16, f.move and f.move.index or 0)
		buffer.writeu8(b, o + 17, (f.dir or 1) + (f.stance and f.stance.index or 0) * 4 + math.min(f.stacks, 15) * 16)
		buffer.writeu8(b, o + 18, f.target and slots[f.target] or 0)
		buffer.writeu16(b, o + 19, math.clamp(math.floor((f.wind or 0) * 1000), 0, 65535))
		local bleeding, burning = false, false
		for _, d in f.dots do
			if d.kind == "burn" then burning = true else bleeding = true end
		end
		buffer.writeu8(b, o + 21, flag(sim:unblockable(f), 1) + flag(sim:armored(f), 2) + flag(f.winded, 4) + flag(f.wrathT > 0, 8)
			+ flag(f.running, 16) + flag(bleeding, 32) + flag(burning, 64) + flag(f.exec, 128))
		buffer.writeu8(b, o + 22, u8(f.shield))
		buffer.writeu8(b, o + 23, flag(f.fell, 1) + flag(f.hasteT > 0, 2) + flag(f.weakT > 0, 4) + flag(f.boldT > 0, 8) + flag(f.safeT > 0, 16) + flag(f.mendT > 0, 32) + flag(f.executed, 64) + flag(f.caught, 128))
		buffer.writeu8(b, o + 24, f.ack or 0)
	end
	if dom then
		local o = size
		buffer.writeu16(b, o, math.clamp(dom.score[1], 0, 65535))
		buffer.writeu16(b, o + 2, math.clamp(dom.score[2], 0, 65535))
		buffer.writeu8(b, o + 4, flag(dom.breaking[1], 1) + flag(dom.breaking[2], 2))
		for i = 1, 3 do
			local z = dom.zones[i]
			buffer.writeu8(b, o + 3 + i * 2, z.owner + flag(z.contested, 4) + flag(z.boosted, 8))
			buffer.writei8(b, o + 4 + i * 2, signed(z.cap * 100))
		end
		o += ZONES
		for i, f in fighters do
			local w = dom.who[f.id]
			buffer.writeu8(b, o, if w.wait then math.clamp(math.ceil(w.wait), 1, 255) else 0)
			buffer.writeu16(b, o + 1, math.clamp(math.floor(w.renown), 0, 65535))
			o += SEAT
		end
		buffer.writeu8(b, o, if list then #list else 255)
		o += 1
		for _, s in list or {} do
			buffer.writeu8(b, o, s.id)
			buffer.writei8(b, o + 1, signed(s.x * 5))
			buffer.writei16(b, o + 2, math.clamp(math.floor(s.z * 100 + 0.5), -32768, 32767))
			buffer.writeu8(b, o + 4, flag(s.team == 2, 1) + s.st * 2 + math.floor(s.yaw / pi * 16 + 0.5) % 32 * 8)
			o += MAN
		end
	end
	return b
end

local function unpackField(b: buffer, o: number, n: number): Field
	local fl = buffer.readu8(b, o + 4)
	local f: Field = {
		score = { buffer.readu16(b, o), buffer.readu16(b, o + 2) }, breaking = { bit32.band(fl, 1) > 0, bit32.band(fl, 2) > 0 },
		zones = {}, wait = {}, renown = {}, men = nil,
	}
	for i = 1, 3 do
		local z = buffer.readu8(b, o + 3 + i * 2)
		f.zones[i] = { owner = z % 4, contested = bit32.band(z, 4) > 0, boosted = bit32.band(z, 8) > 0, cap = buffer.readi8(b, o + 4 + i * 2) / 100 }
	end
	o += ZONES
	for i = 1, n do
		f.wait[i], f.renown[i] = buffer.readu8(b, o), buffer.readu16(b, o + 1)
		o += SEAT
	end
	local count = buffer.readu8(b, o)
	o += 1
	if count < 255 and buffer.len(b) >= o + count * MAN then
		local men: { Man } = {}
		for i = 1, count do
			local mix = buffer.readu8(b, o + 4)
			men[i] = { id = buffer.readu8(b, o), x = buffer.readi8(b, o + 1) / 5, z = buffer.readi16(b, o + 2) / 100, team = mix % 2 + 1, st = mix // 2 % 4, yaw = mix // 8 / 16 * pi }
			o += MAN
		end
		f.men = men
	end
	return f
end

function NetCodec.unpack(b: buffer): (number, { Row }, Field?)
	local rows: { Row } = {}
	local n = buffer.readu8(b, 4)
	if buffer.len(b) < HEAD + ROW * n then return 0, rows end
	for i = 1, n do
		local o = HEAD + (i - 1) * ROW
		local gs, fl, mix, more = buffer.readu8(b, o + 10), buffer.readu8(b, o + 21), buffer.readu8(b, o + 17), buffer.readu8(b, o + 23)
		local row: any = {
			slot = buffer.readu8(b, o),
			x = buffer.readi16(b, o + 1) / 100,
			z = buffer.readi16(b, o + 3) / 100,
			yaw = buffer.readi16(b, o + 5) / 32000 * pi,
			hp = buffer.readu8(b, o + 7),
			sta = buffer.readu8(b, o + 8),
			wrath = buffer.readu8(b, o + 9),
			guard = gs % 4,
			st = gs // 4,
			t = buffer.readu16(b, o + 11) / 1000,
			len = buffer.readu16(b, o + 13) / 1000,
			seq = buffer.readu8(b, o + 15),
			move = buffer.readu8(b, o + 16),
			dir = mix % 4,
			stance = mix // 4 % 4,
			stacks = mix // 16,
			target = buffer.readu8(b, o + 18),
			wind = buffer.readu16(b, o + 19) / 1000,
			ub = bit32.band(fl, 1) > 0,
			armored = bit32.band(fl, 2) > 0,
			winded = bit32.band(fl, 4) > 0,
			raging = bit32.band(fl, 8) > 0,
			running = bit32.band(fl, 16) > 0,
			bleeding = bit32.band(fl, 32) > 0,
			burning = bit32.band(fl, 64) > 0,
			exec = bit32.band(fl, 128) > 0,
			shield = buffer.readu8(b, o + 22),
			fell = bit32.band(more, 1) > 0,
			haste = bit32.band(more, 2) > 0,
			weak = bit32.band(more, 4) > 0,
			bold = bit32.band(more, 8) > 0,
			safe = bit32.band(more, 16) > 0,
			mending = bit32.band(more, 32) > 0,
			executed = bit32.band(more, 64) > 0,
			caught = bit32.band(more, 128) > 0,
			ack = buffer.readu8(b, o + 24),
		}
		rows[i] = row
	end
	local field, o = nil :: Field?, HEAD + ROW * n
	if buffer.readu8(b, 5) == 1 and buffer.len(b) >= o + ZONES + SEAT * n + 1 then field = unpackField(b, o, n) end
	return buffer.readf32(b, 0), rows, field
end

return NetCodec
