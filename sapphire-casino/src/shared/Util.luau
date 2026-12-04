local Config = require(script.Parent.Config)

local Util = {}

local redSet: { [number]: boolean } = {}
for _, n in Config.Roulette.RedNumbers do
	redSet[n] = true
end

-- 12345 -> "12,345"
function Util.FormatChips(n: number): string
	local s = tostring(math.floor(math.abs(n)))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if out:sub(1, 1) == "," then
		out = out:sub(2)
	end
	return (if n < 0 then "-" else "") .. out
end

function Util.RouletteColor(n: number): string
	if n == 0 then
		return "Green"
	end
	return if redSet[n] then "Red" else "Black"
end

return Util
