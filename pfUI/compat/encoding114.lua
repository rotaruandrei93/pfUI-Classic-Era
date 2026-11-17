-- pfUI 1.14 compat: the parts of C_EncodingUtil pfUI's share window uses, in plain Lua.
--   SerializeCBOR / DeserializeCBOR   RFC 8949 subset: integers, doubles, text strings, byte strings
--                                     (read as strings), arrays, maps, true / false / null
--   SerializeJSON / DeserializeJSON   for showing an export as text and for importing JSON
-- 1.14 has no C_EncodingUtil; compression (ClassicAPI's CompressString) is not rebuilt, see
-- modules/share.lua for the uncompressed export format.
local compat = _G.pfUI_Compat114
if not compat or compat.encoding114 then return end
compat.encoding114 = true
local function note(label) compat.filled[#compat.filled + 1] = label end

local byte, char, sub, floor, huge = string.byte, string.char, string.sub, math.floor, math.huge
local concat = table.concat

-- ---------------------------------------------------------------- CBOR
local function encodeHead(major, n, out)
  if n < 24 then out[#out + 1] = char(major * 32 + n)
  elseif n < 256 then out[#out + 1] = char(major * 32 + 24, n)
  elseif n < 65536 then out[#out + 1] = char(major * 32 + 25, floor(n / 256), n % 256)
  elseif n < 4294967296 then
    out[#out + 1] = char(major * 32 + 26, floor(n / 16777216) % 256, floor(n / 65536) % 256, floor(n / 256) % 256, n % 256)
  else
    local hi, lo = floor(n / 4294967296), n % 4294967296
    out[#out + 1] = char(major * 32 + 27, floor(hi / 16777216) % 256, floor(hi / 65536) % 256, floor(hi / 256) % 256, hi % 256,
      floor(lo / 16777216) % 256, floor(lo / 65536) % 256, floor(lo / 256) % 256, lo % 256)
  end
end

-- IEEE 754 double, big endian
local function encodeDouble(x, out)
  local sign = 0
  if x < 0 or (x == 0 and 1 / x < 0) then sign = 1; x = -x end
  local e, m
  if x ~= x then e, m = 2047, 2 ^ 51
  elseif x == huge then e, m = 2047, 0
  elseif x == 0 then e, m = 0, 0
  else
    local mant, exp = math.frexp(x) -- x = mant * 2^exp, 0.5 <= mant < 1
    e = exp + 1022
    if e <= 0 then m = x / 2 ^ -1074; e = 0
    else m = (mant * 2 - 1) * 2 ^ 52 end
  end
  local hi = sign * 2147483648 + e * 1048576 + floor(m / 4294967296)
  local lo = m % 4294967296
  out[#out + 1] = char(0xFB, floor(hi / 16777216) % 256, floor(hi / 65536) % 256, floor(hi / 256) % 256, hi % 256,
    floor(lo / 16777216) % 256, floor(lo / 65536) % 256, floor(lo / 256) % 256, lo % 256)
end

local function isArray(t)
  local n = 0
  for k in pairs(t) do
    if type(k) ~= "number" or k < 1 or k ~= floor(k) then return false end
    n = n + 1
  end
  for i = 1, n do if t[i] == nil then return false end end
  return true, n
end

local function encode(v, out, depth)
  if depth > 64 then error("SerializeCBOR: table nested too deep", 0) end
  local t = type(v)
  if t == "nil" then out[#out + 1] = char(0xF6)
  elseif t == "boolean" then out[#out + 1] = char(v and 0xF5 or 0xF4)
  elseif t == "number" then
    if v == floor(v) and v >= -2 ^ 53 and v <= 2 ^ 53 then
      if v >= 0 then encodeHead(0, v, out) else encodeHead(1, -1 - v, out) end
    else encodeDouble(v, out) end
  elseif t == "string" then encodeHead(3, #v, out); out[#out + 1] = v
  elseif t == "table" then
    local arr, n = isArray(v)
    if arr and n > 0 then
      encodeHead(4, n, out)
      for i = 1, n do encode(v[i], out, depth + 1) end
    else
      local keys = {}
      for k in pairs(v) do keys[#keys + 1] = k end
      -- a stable order, so the same profile gives the same export
      table.sort(keys, function(a, b)
        local ta, tb = type(a), type(b)
        if ta ~= tb then return ta < tb end
        if ta == "number" or ta == "string" then return a < b end
        return tostring(a) < tostring(b)
      end)
      encodeHead(5, #keys, out)
      for _, k in ipairs(keys) do encode(k, out, depth + 1); encode(v[k], out, depth + 1) end
    end
  else
    error("SerializeCBOR: cannot encode a " .. t, 0)
  end
end

local function SerializeCBOR(v)
  local out = {}
  encode(v, out, 0)
  return concat(out)
end

local function DeserializeCBOR(s)
  local pos = 1
  local function u8() local b = byte(s, pos); if not b then error("DeserializeCBOR: truncated", 0) end pos = pos + 1; return b end
  local function uN(n) local v = 0; for _ = 1, n do v = v * 256 + u8() end return v end
  local function arg(info)
    if info < 24 then return info
    elseif info == 24 then return uN(1) elseif info == 25 then return uN(2)
    elseif info == 26 then return uN(4) elseif info == 27 then return uN(8) end
    error("DeserializeCBOR: unsupported length", 0)
  end
  local function half(h)
    local sign, e, m = floor(h / 32768), floor(h / 1024) % 32, h % 1024
    local v
    if e == 0 then v = m * 2 ^ -24 elseif e == 31 then v = m == 0 and huge or 0 / 0 else v = (m + 1024) * 2 ^ (e - 25) end
    return sign == 1 and -v or v
  end
  local function single(b)
    local sign, e, m = floor(b / 2147483648), floor(b / 8388608) % 256, b % 8388608
    local v
    if e == 0 then v = m * 2 ^ -149 elseif e == 255 then v = m == 0 and huge or 0 / 0 else v = (m + 8388608) * 2 ^ (e - 150) end
    return sign == 1 and -v or v
  end
  local function double()
    local hi, lo = uN(4), uN(4)
    local sign, e = floor(hi / 2147483648), floor(hi / 1048576) % 2048
    local m = (hi % 1048576) * 4294967296 + lo
    local v
    if e == 0 then v = m * 2 ^ -1074 elseif e == 2047 then v = m == 0 and huge or 0 / 0 else v = (m + 2 ^ 52) * 2 ^ (e - 1075) end
    return sign == 1 and -v or v
  end
  local decode
  function decode(depth)
    if depth > 64 then error("DeserializeCBOR: nested too deep", 0) end
    local ib = u8()
    local major, info = floor(ib / 32), ib % 32
    if major == 0 then return arg(info)
    elseif major == 1 then return -1 - arg(info)
    elseif major == 2 or major == 3 then
      local n = arg(info)
      local v = sub(s, pos, pos + n - 1)
      if #v < n then error("DeserializeCBOR: truncated", 0) end
      pos = pos + n
      return v
    elseif major == 4 then
      local t = {}
      for i = 1, arg(info) do t[i] = decode(depth + 1) end
      return t
    elseif major == 5 then
      local t = {}
      for _ = 1, arg(info) do
        local k = decode(depth + 1)
        local v = decode(depth + 1)
        if k ~= nil then t[k] = v end
      end
      return t
    elseif major == 6 then arg(info); return decode(depth + 1) -- tags are ignored
    else
      if info == 20 then return false elseif info == 21 then return true
      elseif info == 22 or info == 23 then return nil
      elseif info == 25 then return half(uN(2))
      elseif info == 26 then return single(uN(4))
      elseif info == 27 then return double() end
      error("DeserializeCBOR: unsupported item", 0)
    end
  end
  local v = decode(0)
  return v
end

-- ---------------------------------------------------------------- JSON
local escapes = { ['"'] = '\\"', ['\\'] = '\\\\', ['\b'] = '\\b', ['\f'] = '\\f', ['\n'] = '\\n', ['\r'] = '\\r', ['\t'] = '\\t' }
local function jsonString(s)
  return '"' .. s:gsub('[%c"\\]', function(c) return escapes[c] or string.format("\\u%04x", byte(c)) end) .. '"'
end

local function jsonEncode(v, out, indent, depth)
  local t = type(v)
  if t == "nil" then out[#out + 1] = "null"
  elseif t == "boolean" then out[#out + 1] = v and "true" or "false"
  elseif t == "number" then
    if v ~= v or v == huge or v == -huge then out[#out + 1] = "null"
    elseif v == floor(v) and math.abs(v) < 1e15 then out[#out + 1] = string.format("%d", v)
    else out[#out + 1] = string.format("%.17g", v) end
  elseif t == "string" then out[#out + 1] = jsonString(v)
  elseif t == "table" then
    local pad = "\n" .. string.rep("  ", depth + 1)
    local arr, n = isArray(v)
    if arr and n > 0 then
      out[#out + 1] = "["
      for i = 1, n do
        out[#out + 1] = (i > 1 and "," or "") .. pad
        jsonEncode(v[i], out, indent, depth + 1)
      end
      out[#out + 1] = "\n" .. string.rep("  ", depth) .. "]"
    else
      local keys = {}
      for k in pairs(v) do keys[#keys + 1] = k end
      table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
      out[#out + 1] = "{"
      for i, k in ipairs(keys) do
        out[#out + 1] = (i > 1 and "," or "") .. pad .. jsonString(tostring(k)) .. ": "
        jsonEncode(v[k], out, indent, depth + 1)
      end
      out[#out + 1] = (#keys > 0 and ("\n" .. string.rep("  ", depth)) or "") .. "}"
    end
  else
    error("SerializeJSON: cannot encode a " .. t, 0)
  end
end

local function SerializeJSON(v)
  local out = {}
  jsonEncode(v, out, true, 0)
  return concat(out)
end

local function DeserializeJSON(s)
  local pos = 1
  local function ws() pos = s:find("[^ \t\r\n]", pos) or #s + 1 end
  local value
  local function str()
    local out = {}
    pos = pos + 1
    while true do
      local c = sub(s, pos, pos)
      if c == "" then error("DeserializeJSON: unterminated string", 0)
      elseif c == '"' then pos = pos + 1; break
      elseif c == "\\" then
        local e = sub(s, pos + 1, pos + 1)
        local map = { b = "\b", f = "\f", n = "\n", r = "\r", t = "\t", ['"'] = '"', ["\\"] = "\\", ["/"] = "/" }
        if e == "u" then
          local code = tonumber(sub(s, pos + 2, pos + 5), 16) or 63
          if code < 128 then out[#out + 1] = char(code)
          elseif code < 2048 then out[#out + 1] = char(192 + floor(code / 64), 128 + code % 64)
          else out[#out + 1] = char(224 + floor(code / 4096), 128 + floor(code / 64) % 64, 128 + code % 64) end
          pos = pos + 6
        else
          out[#out + 1] = map[e] or e
          pos = pos + 2
        end
      else
        out[#out + 1] = c
        pos = pos + 1
      end
    end
    return concat(out)
  end
  function value(depth)
    if depth > 64 then error("DeserializeJSON: nested too deep", 0) end
    ws()
    local c = sub(s, pos, pos)
    if c == "{" then
      local t = {}
      pos = pos + 1; ws()
      if sub(s, pos, pos) == "}" then pos = pos + 1; return t end
      while true do
        ws()
        if sub(s, pos, pos) ~= '"' then error("DeserializeJSON: key expected", 0) end
        local k = str()
        ws()
        if sub(s, pos, pos) ~= ":" then error("DeserializeJSON: ':' expected", 0) end
        pos = pos + 1
        t[tonumber(k) or k] = value(depth + 1)
        ws()
        local d = sub(s, pos, pos); pos = pos + 1
        if d == "}" then return t elseif d ~= "," then error("DeserializeJSON: ',' expected", 0) end
      end
    elseif c == "[" then
      local t = {}
      pos = pos + 1; ws()
      if sub(s, pos, pos) == "]" then pos = pos + 1; return t end
      local n = 0 -- (not #t: a null leaves a hole)
      while true do
        n = n + 1
        t[n] = value(depth + 1)
        ws()
        local d = sub(s, pos, pos); pos = pos + 1
        if d == "]" then return t elseif d ~= "," then error("DeserializeJSON: ',' expected", 0) end
      end
    elseif c == '"' then return str()
    elseif sub(s, pos, pos + 3) == "true" then pos = pos + 4; return true
    elseif sub(s, pos, pos + 4) == "false" then pos = pos + 5; return false
    elseif sub(s, pos, pos + 3) == "null" then pos = pos + 4; return nil
    else
      local num = s:match("^-?%d+%.?%d*[eE]?[-+]?%d*", pos)
      if not num or num == "" then error("DeserializeJSON: unexpected '" .. c .. "'", 0) end
      pos = pos + #num
      return tonumber(num)
    end
  end
  return value(0)
end

-- ---------------------------------------------------------------- install
if _G.C_EncodingUtil == nil then _G.C_EncodingUtil = {} end -- only created when the client has none
local CE = C_EncodingUtil
local filled
for name, fn in pairs({ SerializeCBOR = SerializeCBOR, DeserializeCBOR = DeserializeCBOR,
  SerializeJSON = SerializeJSON, DeserializeJSON = DeserializeJSON }) do
  if CE[name] == nil then CE[name] = fn; filled = true end
end
compat.encoding = { SerializeCBOR = SerializeCBOR, DeserializeCBOR = DeserializeCBOR,
  SerializeJSON = SerializeJSON, DeserializeJSON = DeserializeJSON }
if filled then note("C_EncodingUtil CBOR / JSON (Lua)") end
