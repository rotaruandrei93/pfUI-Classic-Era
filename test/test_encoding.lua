-- Offline test for compat/encoding114.lua: CBOR against the RFC 8949 appendix A examples,
-- round trips of a profile-like table, JSON both ways.
-- Run: lua5.1 test/test_encoding.lua (from the repo root)
local fails, passes = 0, 0
local function check(c, m) if c then passes = passes + 1 else fails = fails + 1; print("FAIL: " .. m) end end
local function hex(s) return (s:gsub(".", function(c) return string.format("%02x", c:byte()) end)) end

pfUI_Compat114 = { filled = {} }
dofile("pfUI/compat/encoding114.lua")
local E = pfUI_Compat114.encoding

-- RFC 8949 appendix A
local vectors = {
  { 0, "00" }, { 1, "01" }, { 23, "17" }, { 24, "1818" }, { 100, "1864" }, { 1000, "1903e8" },
  { 1000000, "1a000f4240" }, { 1000000000000, "1b000000e8d4a51000" }, { -1, "20" }, { -100, "3863" },
  { -1000, "3903e7" }, { 1.1, "fb3ff199999999999a" }, { -4.1, "fbc010666666666666" }, { 1.0e300, "fb7e37e43c8800759c" },
  { false, "f4" }, { true, "f5" }, { "", "60" }, { "a", "6161" }, { "IETF", "6449455446" },
  { "\"\\", "62225c" }, { "\195\188", "62c3bc" },
}
for _, v in ipairs(vectors) do
  local got = hex(E.SerializeCBOR(v[1]))
  check(got == v[2], "CBOR encode " .. tostring(v[1]) .. " = " .. v[2] .. " (got " .. got .. ")")
end
check(hex(E.SerializeCBOR({ 1, 2, 3 })) == "83010203", "CBOR encode [1,2,3]")
check(hex(E.SerializeCBOR({ a = 1, b = { 2, 3 } })) == "a26161016162820203", "CBOR encode {a:1,b:[2,3]}")

-- decode the same vectors back
local function unhex(h) return (h:gsub("..", function(x) return string.char(tonumber(x, 16)) end)) end
for _, v in ipairs(vectors) do
  local got = E.DeserializeCBOR(unhex(v[2]))
  check(got == v[1], "CBOR decode " .. v[2] .. " = " .. tostring(v[1]) .. " (got " .. tostring(got) .. ")")
end
-- half and single precision floats (written by other encoders)
check(E.DeserializeCBOR(unhex("f93e00")) == 1.5, "CBOR decode half 1.5")
check(E.DeserializeCBOR(unhex("fa47c35000")) == 100000, "CBOR decode single 100000")
check(E.DeserializeCBOR(unhex("f6")) == nil, "CBOR decode null")

-- a profile-like table survives the round trip
local profile = {
  global = { font_size = "12", font_default = "Interface\\AddOns\\pfUI\\fonts\\Myriad-Pro.ttf" },
  bars = { [1] = { enable = "1", buttons = "12" }, pagemastershift = "0" },
  position = { pfPlayer = { xpos = -183.5, ypos = 210, parent = "UIParent" } },
  list = { "a", "b", "c" }, empty = {},
}
local back = E.DeserializeCBOR(E.SerializeCBOR(profile))
check(back.global.font_default == profile.global.font_default, "round trip: string with backslashes")
check(back.bars[1].buttons == "12" and back.bars.pagemastershift == "0", "round trip: mixed keys")
check(back.position.pfPlayer.xpos == -183.5 and back.position.pfPlayer.ypos == 210, "round trip: numbers")
check(back.list[3] == "c" and type(back.empty) == "table", "round trip: arrays and empty tables")
check(E.SerializeCBOR(profile) == E.SerializeCBOR(back), "round trip: same bytes again (stable key order)")
check(not pcall(E.DeserializeCBOR, unhex("6461")), "truncated input is an error, not a crash")

-- JSON
local json = E.SerializeJSON(profile)
local fromjson = E.DeserializeJSON(json)
check(fromjson.global.font_default == profile.global.font_default, "JSON round trip: string")
check(fromjson.position.pfPlayer.xpos == -183.5, "JSON round trip: number")
check(fromjson.bars[1].enable == "1", "JSON round trip: numeric key")
check(fromjson.list[2] == "b", "JSON round trip: array")
local parsed = E.DeserializeJSON('{"a": [1, 2.5, true, null, "x\\ny\\u00fc"], "b": {}}')
check(parsed.a[2] == 2.5 and parsed.a[3] == true and parsed.a[5] == "x\ny\195\188", "JSON parse: types and escapes")
check(not pcall(E.DeserializeJSON, '{"a": }'), "JSON parse: bad input is an error")

print(passes .. " passed, " .. fails .. " failed")
os.exit(fails == 0 and 0 or 1)
