--!strict
-- OATHSTEEL: compact snapshots. 25 bytes per fighter, so a full 4v4 stays far below the
-- 1000 byte limit of an UnreliableRemoteEvent.
local NetCodec = {}

local HEAD, ROW = 7, 25
local pi = math.pi

export type Row = {
	slot: number, x: number, z: number, yaw: number, hp: number, sta: number, wrath: number,
	guard: number, st: number, t: number, len: number, seq: number, move: number, dir: number, stance: number,
	stacks: number, target: number, wind: number, ub: boolean, armored: boolean, winded: boolean, raging: boolean, running: boolean, bleeding: boolean, burning: boolean, exec: boolean,
	ack: number, -- the last intent of this fighter the server had handled
}

local function flag(v: any, bit: number): number
	return if v then bit else 0
end
local function u8(n: number): number
	return math.clamp(math.floor(n + 0.5), 0, 255)
end

-- fighters: array of sim fighters in slot order; slots: id -> slot
function NetCodec.pack(sim: any, fighters: { any }, slots: { [any]: number }, time: number): buffer
	local b = buffer.create(HEAD + ROW * #fighters)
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
		buffer.writeu8(b, o + 23, flag(f.fell, 1))
		buffer.writeu8(b, o + 24, f.ack or 0)
	end
	return b
end

function NetCodec.unpack(b: buffer): (number, { Row })
	local rows: { Row } = {}
	local n = buffer.readu8(b, 4)
	if buffer.len(b) < HEAD + ROW * n then return 0, rows end
	for i = 1, n do
		local o = HEAD + (i - 1) * ROW
		local gs, fl, mix = buffer.readu8(b, o + 10), buffer.readu8(b, o + 21), buffer.readu8(b, o + 17)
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
			fell = buffer.readu8(b, o + 23) > 0,
			ack = buffer.readu8(b, o + 24),
		}
		rows[i] = row
	end
	return buffer.readf32(b, 0), rows
end

return NetCodec
