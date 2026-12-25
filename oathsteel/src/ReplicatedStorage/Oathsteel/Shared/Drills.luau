-- OATHSTEEL training: the steps, what each one asks for, and why. Words in {braces} are inputs; the
-- interface shows them as the button of whatever the player is holding right now.
return {
	{ id = "move", need = 24, En = "Walk around your opponent", how = "Move with {move}. You always face the enemy you are locked on to." },
	{ id = "guard", need = 3, En = "Point your guard up, left and right", how = "Choose the side with {guard}. Your side is the GOLD blade in the sign." },
	{ id = "light", need = 3, En = "Land 3 light attacks", how = "Pick a side the enemy is NOT guarding, then press {light}." },
	{ id = "heavy", need = 2, En = "Land 2 heavy attacks", how = "Slower but much stronger: press {heavy}." },
	{ id = "block", need = 3, En = "Block 3 attacks", how = "One side of the sign turns RED. Point {guard} to that side." },
	{ id = "parry", need = 2, En = "Parry 2 heavy attacks", how = "Guard the red side, then press {heavy} the moment it flashes WHITE. Parry a light attack and your next heavy is free." },
	{ id = "dodge", need = 2, En = "Dodge 2 bashes", how = "An ORANGE ring cannot be blocked: push {move} sideways and press {dodge}." },
	{ id = "gb", need = 1, En = "Break the enemy's guard", how = "Get close, press {gb}, then {heavy} for a free hit. {gb} again throws them where {move} points." },
	{ id = "break", need = 1, En = "Escape a guardbreak", how = "The moment the red shield shows on you, press {gb}." },
	{ id = "execute", need = 1, En = "Finish with an execution", how = "Win with {heavy}. Press {heavy} again for the main finish or {light} for the alternate." },
}
