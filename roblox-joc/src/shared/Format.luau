-- 1234 -> "1.2K"
local SUFFIXES = { "", "K", "M", "B", "T" }

return function(value: number): string
	local index = 1
	while value >= 1000 and index < #SUFFIXES do
		value /= 1000
		index += 1
	end
	if index == 1 then
		return tostring(math.floor(value))
	end
	-- taie, nu rotunjeste, ca sa nu arate niciodata mai mult decat ai
	local text = string.format("%.1f", math.floor(value * 10) / 10)
	return (string.gsub(text, "%.0$", "")) .. SUFFIXES[index]
end
