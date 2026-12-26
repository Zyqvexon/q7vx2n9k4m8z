-- Velox Decompiler V18 | structured lifter + adaptive UI
local Config = {
    supportedVersions = {min = 3, max = 14},
    builtins = {},
    opcodeMeta = nil,
    fastcallNames = nil,
    debugMode = false,
}

local Variable = {}
Variable.__index = Variable

function Variable.new(name)
    local self = setmetatable({}, Variable)
    self.name = name
    self.value = nil
    self.ssaVersion = 1
    self.useCount = 0
    self.isDeclared = false
    self.content = nil
    self.register = nil
    return self
end

local Instruction = {}
Instruction.__index = Instruction

function Instruction.new(opcode, name, rawWord)
    local self = setmetatable({}, Instruction)
    self.opcode = opcode
    self.name = name
    self.raw = rawWord
    self.A = nil
    self.B = nil
    self.C = nil
    self.D = nil
    self.E = nil
    self.aux = nil
    self.meta = nil
    self.pc = nil
    return self
end

local Constant = {}
Constant.__index = Constant

function Constant.new(constType, value)
    local self = setmetatable({}, Constant)
    self.type = constType
    self.value = value
    return self
end

function Constant:getValue()
    return self.value
end

local Upvalue = {}
Upvalue.__index = Upvalue

function Upvalue.new(index, name)
    local self = setmetatable({}, Upvalue)
    self.index = index
    self.name = name or ("_upval" .. tostring(index))
    return self
end

local Local = {}
Local.__index = Local

function Local.new(register, name, startPc, endPc)
    local self = setmetatable({}, Local)
    self.register = register
    self.name = name
    self.startPc = startPc
    self.endPc = endPc
    return self
end

local Block = {}
Block.__index = Block

function Block.new(startPc)
    local self = setmetatable({}, Block)
    self.startPc = startPc
    self.endPc = startPc
    self.instructions = {}
    self.successors = {}
    self.predecessors = {}
    self.phiNodes = {}
    return self
end

local Proto = {}
Proto.__index = Proto

function Proto.new(index)
    local self = setmetatable({}, Proto)
    self.index = index
    self.name = nil
    self.parameterCount = 0
    self.upvalueCount = 0
    self.isVararg = false
    self.maxStackSize = 0
    self.instructions = {}
    self.constants = {}
    self.locals = {}
    self.upvalues = {}
    self.children = {}
    self.lineDefined = 0
    self.lastLineDefined = 0
    self.hasLineInfo = false
    self.hasDebugInfo = false
    self.parseWarnings = {}
    self.cfgWarnings = {}
    return self
end
local function isBuiltin(name)
    if not name or type(name) ~= "string" then return false end
    return Config.builtins[name] == true
end
local function addBuiltin(name)
    if name and type(name) == "string" then
        Config.builtins[name] = true
    end
end
local function addBuiltins(names)
    if type(names) ~= "table" then return end
    for _, name in ipairs(names) do
        addBuiltin(name)
    end
end
local defaultFastcallNames = {
	[0] = "assert", [1] = "abs", [2] = "acos", [3] = "asin", [4] = "atan2", [5] = "atan", [6] = "ceil", [7] = "cosh",
	[8] = "cos", [9] = "deg", [10] = "exp", [11] = "floor", [12] = "fmod", [13] = "frexp", [14] = "ldexp",
	[15] = "log10", [16] = "log", [17] = "max", [18] = "min", [19] = "modf", [20] = "pow", [21] = "rad",
	[22] = "sinh", [23] = "sin", [24] = "sqrt", [25] = "tanh", [26] = "tan", [27] = "type", [28] = "typeof",
	[29] = "rawset", [30] = "rawget", [31] = "rawequal", [32] = "tinsert", [33] = "tunpack", [34] = "vector",
	[35] = "countlz", [36] = "countrz", [37] = "select", [38] = "rawlen", [39] = "getmetatable", [40] = "setmetatable",
	[41] = "tonumber", [42] = "tostring", [43] = "byteswap", [44] = "clamp", [45] = "sign", [46] = "round",
	[47] = "sub", [48] = "char", [49] = "byte", [50] = "len", [51] = "arshift", [52] = "band", [53] = "bnot",
	[54] = "bor", [55] = "bxor", [56] = "btest", [57] = "extract", [58] = "lrotate", [59] = "lshift", [60] = "replace",
	[61] = "rrotate", [62] = "rshift", [63] = "extractk", [64] = "lerp", [65] = "vectorlerp", [66] = "isnan",
	[67] = "isinf", [68] = "isfinite", [69] = "integercreate", [70] = "integertonumber", [71] = "integerneg",
	[72] = "integeradd", [73] = "integersub", [74] = "integermul", [75] = "integerdiv", [76] = "integermin",
	[77] = "integermax", [78] = "integerrem", [79] = "integeridiv", [80] = "integerudiv", [81] = "integerurem",
	[82] = "integermod", [83] = "integerclamp", [84] = "integerband", [85] = "integerbor", [86] = "integerbnot",
	[87] = "integerbxor", [88] = "integerlt", [89] = "integerle", [90] = "integerult", [91] = "integerule",
	[92] = "integergt", [93] = "integerge", [94] = "integerugt", [95] = "integeruge", [96] = "integerlshift",
	[97] = "integerrshift", [98] = "integerarshift", [99] = "integerlrotate", [100] = "integerrrotate", [101] = "integerextract",
	[102] = "integerbtest", [103] = "integercountrz", [104] = "integercountlz", [105] = "integerbswap",
	[106] = "bufferreadlong", [107] = "bufferwritelong", [108] = "vectormagnitude", [109] = "vectornormalize",
	[110] = "vectorcross", [111] = "vectordot", [112] = "vectorfloor", [113] = "vectorceil", [114] = "vectorabs",
	[115] = "vectorsign", [116] = "vectorclamp", [117] = "vectormin", [118] = "vectormax"
}
local builtinLibraries = {
	math = {
		abs = true, acos = true, asin = true, atan = true, atan2 = true, ceil = true, clamp = true, cos = true,
		cosh = true, deg = true, exp = true, floor = true, fmod = true, frexp = true, ldexp = true, lerp = true,
		log = true, log10 = true, max = true, min = true, modf = true, noise = true, pow = true, rad = true,
		random = true, randomseed = true, round = true, sign = true, sin = true, sinh = true, sqrt = true,
		tan = true, tanh = true, isnan = true, isinf = true, isfinite = true
	},
	bit32 = {
		arshift = true, band = true, bnot = true, bor = true, btest = true, bxor = true, byteswap = true,
		countlz = true, countrz = true, extract = true, lrotate = true, lshift = true, replace = true,
		rrotate = true, rshift = true
	},
	string = {
		byte = true, char = true, find = true, format = true, gmatch = true, gsub = true, len = true,
		lower = true, match = true, rep = true, reverse = true, split = true, sub = true, upper = true
	},
	table = {
		clear = true, clone = true, concat = true, create = true, find = true, freeze = true, insert = true,
		isfrozen = true, maxn = true, move = true, remove = true, sort = true, unpack = true
	},
	buffer = {
		create = true, fromstring = true, len = true, tostring = true, copy = true, fill = true,
		readi8 = true, readu8 = true, writei8 = true, writeu8 = true, readi16 = true, readu16 = true,
		writei16 = true, writeu16 = true, readi32 = true, readu32 = true, writei32 = true, writeu32 = true,
		readf32 = true, writef32 = true, readf64 = true, writef64 = true, readstring = true, writestring = true,
		readinteger = true, writeinteger = true
	},
	coroutine = {
		close = true, create = true, isyieldable = true, resume = true, running = true, status = true,
		wrap = true, yield = true
	},
	os = {
		clock = true, date = true, difftime = true, time = true
	},
	utf8 = {
		char = true, codepoint = true, codes = true, len = true, offset = true, charpattern = true,
		graphemes = true
	},
	vector = {
		create = true, magnitude = true, normalize = true, cross = true, dot = true, floor = true,
		ceil = true, abs = true, sign = true, clamp = true, min = true, max = true, lerp = true
	},
	integer = {
		add = true, sub = true, mul = true, div = true, idiv = true, udiv = true, mod = true, rem = true,
		urem = true, neg = true, create = true, clamp = true, min = true, max = true, band = true,
		bor = true, bxor = true, bnot = true, btest = true, bswap = true, lt = true, le = true,
		gt = true, ge = true, ult = true, ule = true, ugt = true, uge = true, lshift = true, rshift = true,
		arshift = true, lrotate = true, rrotate = true, countlz = true, countrz = true, extract = true,
		tonumber = true
	}
}
local function libraryHasMethod(library, method)
	if not builtinLibraries[library] then
		return false
	end
	return builtinLibraries[library][method] == true
end
Config.fastcallNames = defaultFastcallNames
for _, fastcallName in pairs(Config.fastcallNames) do
    if fastcallName and type(fastcallName) == "string" then
        addBuiltin(fastcallName)
    end
end
local BytecodeDumper = {
    dump = function(target)
        if type(target) == "string" then
            return target
        end

        local errors = {}
        local candidates = {}

        if type(dumpstring) == "function" then
            candidates[#candidates + 1] = dumpstring
        end
        if type(getscriptbytecode) == "function" then
            candidates[#candidates + 1] = getscriptbytecode
        end

        for _, getter in ipairs(candidates) do
            local ok, value = pcall(getter, target)
            if ok and type(value) == "string" and #value > 0 then
                local lowered = string.lower(value)
                local failed = lowered:find("unable to decompress bytecode", 1, true)
                    or lowered:find("failed to decompress bytecode", 1, true)
                    or lowered:find("hash mismatch", 1, true)
                    or lowered:find("zstd decompression", 1, true)
                if not failed then
                    return value
                end
                errors[#errors + 1] = value
            elseif not ok then
                errors[#errors + 1] = tostring(value)
            end
        end

        if #errors > 0 then
            return nil, table.concat(errors, " | ")
        end
        return nil, "No supported bytecode retrieval function is available"
    end,
}
local function getBytecode(target)
    local bytecode, err = BytecodeDumper.dump(target)
    if type(bytecode) == "string" then
        local lowered = bytecode:lower()
        local knownErrors = {
            "unable to decompress bytecode",
            "failed to decompress bytecode",
            "hash mismatch",
            "zstd decompression",
        }
        for _, marker in ipairs(knownErrors) do
            if lowered:find(marker, 1, true) then
                return nil, bytecode
            end
        end
    end
    return bytecode, err
end
local bit32 = bit32
local bit_band = bit32.band
local bit_bor = bit32.bor
local bit_lshift = bit32.lshift
local bit_rshift = bit32.rshift
local string_byte = string.byte
local string_format = string.format
local string_rep = string.rep
local table_concat = table.concat
local table_insert = table.insert

local debugComments = {}
local function addDebugComment(comment)
    if Config.debugMode then
        table.insert(debugComments, "-- [DEBUG] " .. comment)
    end
end

local function addDebugCommentf(fmt, ...)
    if Config.debugMode then
        table.insert(debugComments, "-- [DEBUG] " .. string_format(fmt, ...))
    end
end

local function getDebugComments()
    local comments = table_concat(debugComments, "\n")
    debugComments = {}
    return comments
end

local function clearDebugComments()
    debugComments = {}
end

local function readU8(data, pos)
	local b = string_byte(data, pos + 1)
	return b
end
local function readU32(data, pos)
	local b1, b2, b3, b4 = string_byte(data, pos + 1, pos + 4)
	if not b4 then
		return nil
	end
	return bit_bor(
		b1,
		bit_lshift(b2, 8),
		bit_lshift(b3, 16),
		bit_lshift(b4, 24)
	)
end
local function readF32(data, pos)
	local bits = readU32(data, pos)
	if not bits then
		return nil
	end

	local sign = bit_rshift(bits, 31)
	local exp = bit_band(bit_rshift(bits, 23), 0xFF)
	local frac = bit_band(bits, 0x7FFFFF)

	local value

	if exp == 0 then
		if frac == 0 then
			value = 0
		else
			value = (frac / 0x800000) * 2^-126
		end
	elseif exp == 0xFF then
		if frac == 0 then
			value = math.huge
		else
			value = 0 / 0
		end
	else
		value = (1 + frac / 0x800000) * 2^(exp - 127)
	end

	if sign ~= 0 then
		value = -value
	end

	return value
end
local function sign16(x)
	if x >= 0x8000 then
		return x - 0x10000
	end
	return x
end
local function sign24(x)
	if x >= 0x800000 then
		return x - 0x1000000
	end
	return x
end
local function readI32(data, pos)
	local v = readU32(data, pos)
	if not v then
		return nil
	end
	if v >= 0x80000000 then
		v = v - 0x100000000
	end
	return v
end
local function readF64(data, pos)
	local b1, b2, b3, b4, b5, b6, b7, b8 = string_byte(data, pos + 1, pos + 8)
	if not b8 then
		return nil
	end
	local sign = 1
	if b8 >= 128 then
		sign = -1
		b8 = b8 - 128
	end
	local exponent = b8 * 16 + math.floor(b7 / 16)
	local mantissaHigh = b7 % 16
	local mantissaLow = ((b6 * 256 + b5) * 256 + b4) * 65536 + b3 * 256 + b2
	local mantissaFrac = (mantissaHigh * 2 ^ 48 + b6 * 2 ^ 40 + b5 * 2 ^ 32 + b4 * 2 ^ 24 + b3 * 2 ^ 16 + b2 * 2 ^ 8 + b1) / 2 ^ 52
	if exponent == 0 and mantissaFrac == 0 then
		return sign * 0.0
	elseif exponent == 2047 then
		return mantissaFrac == 0 and (sign * math.huge) or (0 / 0)
	elseif exponent == 0 then
		return sign * mantissaFrac * 2 ^ (-1022)
	else
		return sign * (1 + mantissaFrac) * 2 ^ (exponent - 1023)
	end
end
local function readVarInt(data, pos)
    local result = 0
    local shift = 0
    for byteIndex = 1, 5 do
        local byte = readU8(data, pos)
        if not byte then
            return nil, pos
        end
        pos = pos + 1

        -- A 32-bit unsigned varint may use only the low four bits of byte 5.
        if byteIndex == 5 and bit_band(byte, 0xF0) ~= 0 then
            return nil, pos
        end

        result = result + bit_band(byte, 0x7F) * (2 ^ shift)
        if bit_band(byte, 0x80) == 0 then
            return result, pos
        end
        shift = shift + 7
    end
    return nil, pos
end
local function readVarInt64(data, pos)
    local result = 0
    local shift = 0
    for byteIndex = 1, 10 do
        local byte = readU8(data, pos)
        if not byte then
            return nil, pos
        end
        pos = pos + 1

        -- Lua numbers cannot exactly represent every 64-bit integer; the
        -- bytecode fields parsed through this helper are retained as numbers.
        if byteIndex == 10 and bit_band(byte, 0xFE) ~= 0 then
            return nil, pos
        end

        result = result + bit_band(byte, 0x7F) * (2 ^ shift)
        if bit_band(byte, 0x80) == 0 then
            return result, pos
        end
        shift = shift + 7
    end
    return nil, pos
end
local function parseStringTable(data, pos)
	local strings = {}
	local count, newPos = readVarInt(data, pos)
	if not count then
		return strings, pos
	end
	pos = newPos
	for i = 1, count do
		local len, newPos = readVarInt(data, pos)
		if not len then
			break
		end
		pos = newPos
		strings[i] = data:sub(pos + 1, pos + len)
		pos = pos + len
	end
	return strings, pos
end
local defaultOpcodeMeta = {
	[0]  = { name = "NOP",            fmt = "NONE" },
	[1]  = { name = "BREAK",          fmt = "NONE" },
	[2]  = { name = "LOADNIL",        fmt = "A" },
	[3]  = { name = "LOADB",          fmt = "ABC" },
	[4]  = { name = "LOADN",          fmt = "AD" },
	[5]  = { name = "LOADK",          fmt = "AD" },
	[6]  = { name = "MOVE",           fmt = "AB" },
	[7]  = { name = "GETGLOBAL",      fmt = "ABC", aux = true },
	[8]  = { name = "SETGLOBAL",      fmt = "ABC", aux = true },
	[9]  = { name = "GETUPVAL",       fmt = "AB" },
	[10] = { name = "SETUPVAL",       fmt = "AB" },
	[11] = { name = "CLOSEUPVALS",    fmt = "A" },
	[12] = { name = "GETIMPORT",      fmt = "AD", aux = true },
	[13] = { name = "GETTABLE",       fmt = "ABC" },
	[14] = { name = "SETTABLE",       fmt = "ABC" },
	[15] = { name = "GETTABLEKS",     fmt = "ABC", aux = true },
	[16] = { name = "SETTABLEKS",     fmt = "ABC", aux = true },
	[17] = { name = "GETTABLEN",      fmt = "ABC" },
	[18] = { name = "SETTABLEN",      fmt = "ABC" },
	[19] = { name = "NEWCLOSURE",     fmt = "AD" },
	[20] = { name = "NAMECALL",       fmt = "ABC", aux = true },
	[21] = { name = "CALL",           fmt = "ABC" },
	[22] = { name = "RETURN",         fmt = "ABC" },
	[23] = { name = "JUMP",           fmt = "D" },
	[24] = { name = "JUMPBACK",       fmt = "D" },
	[25] = { name = "JUMPIF",         fmt = "AD" },
	[26] = { name = "JUMPIFNOT",      fmt = "AD" },
	[27] = { name = "JUMPIFEQ",       fmt = "AD", aux = true },
	[28] = { name = "JUMPIFLE",       fmt = "AD", aux = true },
	[29] = { name = "JUMPIFLT",       fmt = "AD", aux = true },
	[30] = { name = "JUMPIFNOTEQ",    fmt = "AD", aux = true },
	[31] = { name = "JUMPIFNOTLE",    fmt = "AD", aux = true },
	[32] = { name = "JUMPIFNOTLT",    fmt = "AD", aux = true },
	[33] = { name = "ADD",            fmt = "ABC" },
	[34] = { name = "SUB",            fmt = "ABC" },
	[35] = { name = "MUL",            fmt = "ABC" },
	[36] = { name = "DIV",            fmt = "ABC" },
	[37] = { name = "MOD",            fmt = "ABC" },
	[38] = { name = "POW",            fmt = "ABC" },
	[39] = { name = "ADDK",           fmt = "ABC" },
	[40] = { name = "SUBK",           fmt = "ABC" },
	[41] = { name = "MULK",           fmt = "ABC" },
	[42] = { name = "DIVK",           fmt = "ABC" },
	[43] = { name = "MODK",           fmt = "ABC" },
	[44] = { name = "POWK",           fmt = "ABC" },
	[45] = { name = "AND",            fmt = "ABC" },
	[46] = { name = "OR",             fmt = "ABC" },
	[47] = { name = "ANDK",           fmt = "ABC" },
	[48] = { name = "ORK",            fmt = "ABC" },
	[49] = { name = "CONCAT",         fmt = "ABC" },
	[50] = { name = "NOT",            fmt = "AB" },
	[51] = { name = "MINUS",          fmt = "AB" },
	[52] = { name = "LENGTH",         fmt = "AB" },
	[53] = { name = "NEWTABLE",       fmt = "AB", aux = true },
	[54] = { name = "DUPTABLE",       fmt = "AD" },
	[55] = { name = "SETLIST",        fmt = "ABC", aux = true },
	[56] = { name = "FORNPREP",       fmt = "AD" },
	[57] = { name = "FORNLOOP",       fmt = "AD" },
	[58] = { name = "FORGLOOP",       fmt = "AD", aux = true },
	[59] = { name = "FORGPREP_INEXT", fmt = "AD" },
	[60] = { name = "FASTCALL3",      fmt = "ABC", aux = true },
	[61] = { name = "FORGPREP_NEXT",  fmt = "AD" },
	[62] = { name = "NATIVECALL",     fmt = "NONE" },
	[63] = { name = "GETVARARGS",     fmt = "AB" },
	[64] = { name = "DUPCLOSURE",     fmt = "AD" },
	[65] = { name = "PREPVARARGS",    fmt = "A" },
	[66] = { name = "LOADKX",         fmt = "A", aux = true },
	[67] = { name = "JUMPX",          fmt = "E" },
	[68] = { name = "FASTCALL",       fmt = "AC" },
	[69] = { name = "COVERAGE",       fmt = "E" },
	[70] = { name = "CAPTURE",        fmt = "AB" },
	[71] = { name = "SUBRK",          fmt = "ABC" },
	[72] = { name = "DIVRK",          fmt = "ABC" },
	[73] = { name = "FASTCALL1",      fmt = "ABC" },
	[74] = { name = "FASTCALL2",      fmt = "ABC", aux = true },
	[75] = { name = "FASTCALL2K",     fmt = "ABC", aux = true },
	[76] = { name = "FORGPREP",       fmt = "AD" },
	[77] = { name = "JUMPXEQKNIL",    fmt = "AD", aux = true },
	[78] = { name = "JUMPXEQKB",      fmt = "AD", aux = true },
	[79] = { name = "JUMPXEQKN",      fmt = "AD", aux = true },
	[80] = { name = "JUMPXEQKS",      fmt = "AD", aux = true },
	[81] = { name = "IDIV",           fmt = "ABC" },
	[82] = { name = "IDIVK",          fmt = "ABC" },
	[83] = { name = "GETUDATAKS",     fmt = "ABC", aux = true },
	[84] = { name = "SETUDATAKS",     fmt = "ABC", aux = true },
	[85] = { name = "NAMECALLUDATA",  fmt = "ABC", aux = true },
	[86] = { name = "NEWCLASSMEMBER", fmt = "ABC", aux = true },
	[87] = { name = "CALLFB",         fmt = "ABC", aux = true },
	[88] = { name = "CMPPROTO",       fmt = "AD",  aux = true },
	[89] = { name = "FASTPCALL",      fmt = "ABC" },
}
Config.opcodeMeta = defaultOpcodeMeta
local opcodeMeta = Config.opcodeMeta
local function skipProto(bytecode, pos, version)
	-- Versions 12-14 prefix every proto with its serialized body size.
	-- Use that boundary directly instead of reinterpreting every field here.
	-- This keeps the proto indexer forward-compatible with fields appended inside
	-- the sized proto body (for example newer feedback / optimization metadata).
	if version >= 12 then
		local protoSize, bodyStart = readVarInt(bytecode, pos)
		if protoSize == nil or protoSize < 4 then
			return nil
		end
		local expectedEnd = bodyStart + protoSize
		if expectedEnd > #bytecode or expectedEnd < bodyStart then
			return nil
		end
		return expectedEnd
	end

	pos = pos + 4
	if version >= 4 then
		pos = pos + 1
		local typeSize
		typeSize, pos = readVarInt(bytecode, pos)
		if not typeSize then return nil end
		pos = pos + typeSize
	end

	local sizeCode
	sizeCode, pos = readVarInt(bytecode, pos)
	if not sizeCode then return nil end
	pos = pos + sizeCode * 4

	local constantCount
	constantCount, pos = readVarInt(bytecode, pos)
	if not constantCount then return nil end
	for _ = 1, constantCount do
		local kind = readU8(bytecode, pos)
		if kind == nil then return nil end
		pos = pos + 1
		if kind == 1 then
			pos = pos + 1
		elseif kind == 2 then
			pos = pos + 8
		elseif kind == 3 or kind == 6 then
			local _, nextPos = readVarInt(bytecode, pos)
			if not nextPos then return nil end
			pos = nextPos
		elseif kind == 4 then
			pos = pos + 4
		elseif kind == 5 then
			local keyCount
			keyCount, pos = readVarInt(bytecode, pos)
			if not keyCount then return nil end
			for _ = 1, keyCount do
				local _, nextPos = readVarInt(bytecode, pos)
				if not nextPos then return nil end
				pos = nextPos
			end
		elseif kind == 7 then
			pos = pos + 16
		elseif kind == 8 then
			local pairCount
			pairCount, pos = readVarInt(bytecode, pos)
			if not pairCount then return nil end
			for _ = 1, pairCount do
				local _, nextPos = readVarInt(bytecode, pos)
				if not nextPos then return nil end
				pos = nextPos + 4
			end
		elseif kind == 9 then
			pos = pos + 1
			local _, nextPos = readVarInt64(bytecode, pos)
			if not nextPos then return nil end
			pos = nextPos
		elseif kind == 10 then
			local _, nextPos = readVarInt(bytecode, pos)
			if not nextPos then return nil end
			pos = nextPos
			local propCount
			propCount, pos = readVarInt(bytecode, pos)
			if not propCount then return nil end
			local methodCount
			methodCount, pos = readVarInt(bytecode, pos)
			if not methodCount then return nil end
			for _ = 1, propCount + methodCount do
				local _, nextPos = readVarInt(bytecode, pos)
				if not nextPos then return nil end
				pos = nextPos
			end
		elseif kind == 11 then
			pos = pos + 32
		else
			return nil
		end
	end

	local protoCount
	protoCount, pos = readVarInt(bytecode, pos)
	if not protoCount then return nil end
	for _ = 1, protoCount do
		local _, nextPos = readVarInt(bytecode, pos)
		if not nextPos then return nil end
		pos = nextPos
	end
	local _, nextPos = readVarInt(bytecode, pos)
	if not nextPos then return nil end
	pos = nextPos
	_, nextPos = readVarInt(bytecode, pos)
	if not nextPos then return nil end
	pos = nextPos

	local hasLineInfo = readU8(bytecode, pos)
	if hasLineInfo == nil then return nil end
	pos = pos + 1
	if hasLineInfo == 1 then
		local lineGapLog2 = readU8(bytecode, pos)
		if lineGapLog2 == nil then return nil end
		pos = pos + 1
		local intervals = bit_rshift(sizeCode - 1, lineGapLog2) + 1
		pos = pos + sizeCode + intervals * 4
	end

	local hasDebugInfo = readU8(bytecode, pos)
	if hasDebugInfo == nil then return nil end
	pos = pos + 1
	if hasDebugInfo == 1 then
		local localCount
		localCount, pos = readVarInt(bytecode, pos)
		if not localCount then return nil end
		for _ = 1, localCount do
			local _, nextPos = readVarInt(bytecode, pos)
			if not nextPos then return nil end
			pos = nextPos
			_, nextPos = readVarInt(bytecode, pos)
			if not nextPos then return nil end
			pos = nextPos
			_, nextPos = readVarInt(bytecode, pos)
			if not nextPos then return nil end
			pos = nextPos + 1
		end
		local upvalueCount
		upvalueCount, pos = readVarInt(bytecode, pos)
		if not upvalueCount then return nil end
		for _ = 1, upvalueCount do
			local _, nextPos = readVarInt(bytecode, pos)
			if not nextPos then return nil end
			pos = nextPos
		end
	end

	if version >= 11 then
		local feedbackCount
		feedbackCount, pos = readVarInt(bytecode, pos)
		if not feedbackCount then return nil end
		for _ = 1, feedbackCount do
			pos = pos + 1
			local _, nextPos = readVarInt(bytecode, pos)
			if not nextPos then return nil end
			pos = nextPos
		end
	end

	return pos
end
local function determineEncodingKey(bytecode, config)
    addDebugComment("determineEncodingKey: Starting encoding key determination")
    local pos = 0
    local version = readU8(bytecode, pos)
    if not version then
        addDebugComment("determineEncodingKey: Failed to read bytecode version")
        return nil, "failed to read bytecode version"
    end
    addDebugCommentf("determineEncodingKey: Bytecode version = %d", version)
    local minVer = (config and config.supportedVersions and config.supportedVersions.min) or 3
    local maxVer = (config and config.supportedVersions and config.supportedVersions.max) or 14
    if version < minVer or version > maxVer then
        addDebugCommentf("determineEncodingKey: Unsupported version %d (min=%d, max=%d)", version, minVer, maxVer)
        return nil, "unsupported bytecode version: " .. tostring(version)
    end
    pos = pos + 1
    local typesVersion = 0
    if version >= 4 then
        typesVersion = readU8(bytecode, pos)
        pos += 1
        addDebugCommentf("determineEncodingKey: Types version = %d", typesVersion)
        if typesVersion < 1 or typesVersion > 3 then
            addDebugCommentf("determineEncodingKey: Invalid types version %d", typesVersion)
            return nil, "invalid types version: " .. tostring(typesVersion)
        end
    end
    local stringCount
    stringCount, pos = readVarInt(bytecode, pos)
    if not stringCount then
        addDebugComment("determineEncodingKey: Failed to read string count")
        return nil, "failed to read string count"
    end
    addDebugCommentf("determineEncodingKey: String count = %d", stringCount)
    for _ = 1, stringCount do
        local len
        len, pos = readVarInt(bytecode, pos)
        if not len then
            addDebugComment("determineEncodingKey: Failed to read string length")
            return nil, "failed to read string length"
        end
        pos += len
    end
    if typesVersion == 3 then
        local idx = readU8(bytecode, pos)
        pos += 1
        while idx ~= 0 do
            _, pos = readVarInt(bytecode, pos)
            if not pos then
                return nil, "failed to read userdata type name"
            end
            idx = readU8(bytecode, pos)
            pos += 1
        end
    end
    local protoCount
    protoCount, pos = readVarInt(bytecode, pos)
    if not protoCount or protoCount < 1 then
        addDebugCommentf("determineEncodingKey: Invalid proto count %d", protoCount or 0)
        return nil, "invalid proto count: " .. tostring(protoCount or 0)
    end
    addDebugCommentf("determineEncodingKey: Proto count = %d", protoCount)
    local starts = table.create(protoCount)
    for i = 1, protoCount do
        starts[i] = pos
        pos = skipProto(bytecode, pos, version)
        if not pos then
            addDebugCommentf("determineEncodingKey: Failed to skip proto %d", i - 1)
            return nil, "failed to skip proto " .. tostring(i - 1)
        end
    end
    local mainId
    mainId, pos = readVarInt(bytecode, pos)
    if not mainId or mainId >= protoCount then
        addDebugCommentf("determineEncodingKey: Invalid main proto id %d", mainId or 0)
        return nil, "invalid main proto id: " .. tostring(mainId or 0)
    end
    addDebugCommentf("determineEncodingKey: Main proto id = %d", mainId)
    pos = starts[mainId + 1]
    if version >= 12 then
        local protoSize
        protoSize, pos = readVarInt(bytecode, pos)
        if not protoSize then
            return nil, "failed to read main proto size"
        end
    end
    pos += 4
    if version >= 4 then
        pos += 1
        local typeSize
        typeSize, pos = readVarInt(bytecode, pos)
        if not typeSize then
            return nil, "failed to read type size"
        end
        pos += typeSize
    end
    local instructionCount
    instructionCount, pos = readVarInt(bytecode, pos)
    if not instructionCount or instructionCount < 1 then
        return nil, "invalid instruction count: " .. tostring(instructionCount or 0)
    end
    local firstWord = readU32(bytecode, pos)
    if not firstWord then
        addDebugComment("determineEncodingKey: Failed to read first instruction word")
        return nil, "failed to read first instruction word"
    end
    addDebugCommentf("determineEncodingKey: First instruction word = 0x%08X", firstWord)
    local wire = bit_band(firstWord, 0xFF)
    addDebugCommentf("determineEncodingKey: Wire byte = %d", wire)
    if wire == 65 then
        return 1 -- plain (unencoded) Luau bytecode
    end
    if bit_band(wire * 203, 0xFF) == 65 then
        addDebugComment("determineEncodingKey: Encoding key = 203 (standard)")
        return 203
    end
    for key = 3, 255, 2 do
        if key ~= 203 and bit_band(wire * key, 0xFF) == 65 then
            addDebugCommentf("determineEncodingKey: Encoding key = %d (non-standard)", key)
            return key
        end
    end
    addDebugComment("determineEncodingKey: Could not determine encoding key")
    return nil, "Could not determine encoding key"
end
local function decodeInstruction(word, encodingKey)
	local opcode = bit_band(word, 0xFF)
	if encodingKey then
		opcode = bit_band(opcode * encodingKey, 0xFF)
	end
	local meta = opcodeMeta[opcode]
	local decodedWord = word
	if encodingKey then
		decodedWord = bit_bor(bit_band(word, 0xFFFFFF00), opcode)
	end
	local insn = Instruction.new(opcode, meta and meta.name or ("OP_" .. tostring(opcode)), word)
	addDebugCommentf("decodeInstruction: word=0x%08X, opcode=%d (%s), encodingKey=%s", word, opcode, insn.name, tostring(encodingKey))
	if not meta then
		addDebugCommentf("decodeInstruction: Unknown opcode %d", opcode)
		return insn, nil, 1
	end
	local fmt = meta.fmt
	if fmt == "NONE" then
		return insn, meta, 1
	elseif fmt == "A" then
		insn.A = bit_band(bit_rshift(decodedWord, 8), 0xFF)
	elseif fmt == "AB" then
		insn.A = bit_band(bit_rshift(decodedWord, 8), 0xFF)
		insn.B = bit_band(bit_rshift(decodedWord, 16), 0xFF)
	elseif fmt == "AC" then
		insn.A = bit_band(bit_rshift(decodedWord, 8), 0xFF)
		insn.C = bit_band(bit_rshift(decodedWord, 24), 0xFF)
	elseif fmt == "ABC" then
		insn.A = bit_band(bit_rshift(decodedWord, 8), 0xFF)
		insn.B = bit_band(bit_rshift(decodedWord, 16), 0xFF)
		insn.C = bit_band(bit_rshift(decodedWord, 24), 0xFF)
	elseif fmt == "AD" then
		insn.A = bit_band(bit_rshift(decodedWord, 8), 0xFF)
		insn.D = sign16(bit_rshift(decodedWord, 16))
	elseif fmt == "D" then
		insn.D = sign16(bit_rshift(decodedWord, 16))
	elseif fmt == "E" then
		insn.E = sign24(bit_rshift(decodedWord, 8))
	else
		error("unknown format: " .. tostring(fmt))
	end
	return insn, meta, (meta.aux and 2 or 1)
end
local function resolveConstString(constants, idx)
	if not constants or idx == nil then return nil end
	local c = constants[idx + 1]
	if c and c.type == "string" then
		return c.value
	end
	return nil
end
local function resolveConstNumber(constants, idx)
	if not constants or idx == nil then return nil end
	local c = constants[idx + 1]
	if c and c.type == "number" then
		return c.value
	end
	return nil
end
local regCache = {}
local function reg(n)
	if regCache[n] then
		return regCache[n]
	end
	local result = "R" .. tostring(n)
	regCache[n] = result
	return result
end
local function formatConstLiteral(constants, idx)
	if not constants or idx == nil then return nil end
	local c = constants[idx + 1]
	if not c then return nil end
	if c.type == "string" then
		return string_format("%q", c.value)
	elseif c.type == "number" then
		return tostring(c.value)
	elseif c.type == "boolean" then
		return tostring(c.value)
	elseif c.type == "nil" then
		return "nil"
	elseif c.type == "vector" and type(c.value) == "table" then
		return string_format("Vector3.new(%g, %g, %g)", c.value[1] or 0, c.value[2] or 0, c.value[3] or 0)
	end
	return nil
end
local function decodeAux(insn, auxWord, strings, constants)
	local n = insn.name
	if n == "GETGLOBAL" or n == "SETGLOBAL" or n == "GETTABLEKS" or n == "SETTABLEKS" or n == "NAMECALL" or n == "NEWCLASSMEMBER" then
		local s = resolveConstString(constants, auxWord)
		if s and s ~= "" then
			return string_format("%q", s)
		end
		return nil
	end
	if n == "GETIMPORT" then
		local count = bit_rshift(auxWord, 30)
		local parts = {}
		if count >= 1 then
			local p = bit_band(bit_rshift(auxWord, 20), 0x3FF)
			local s = resolveConstString(constants, p)
			if s and s ~= "" then
				parts[#parts + 1] = s
			else
				parts[#parts + 1] = "K[" .. tostring(p) .. "]"
			end
		end
		if count >= 2 then
			local p = bit_band(bit_rshift(auxWord, 10), 0x3FF)
			local s = resolveConstString(constants, p)
			if s and s ~= "" then
				parts[#parts + 1] = s
			else
				parts[#parts + 1] = "K[" .. tostring(p) .. "]"
			end
		end
		if count >= 3 then
			local p = bit_band(auxWord, 0x3FF)
			local s = resolveConstString(constants, p)
			if s and s ~= "" then
				parts[#parts + 1] = s
			else
				parts[#parts + 1] = "K[" .. tostring(p) .. "]"
			end
		end
		return table_concat(parts, ".")
	end
	if n == "LOADKX" then
		local s = resolveConstString(constants, auxWord)
		return s and string_format("%q", s) or ("K[" .. tostring(auxWord) .. "]")
	end
	if n == "NEWTABLE" then
		local tableSize = insn.B
		local actualSize = (tableSize == 0) and 0 or bit_lshift(1, tableSize - 1)
		return "arraySize=" .. tostring(auxWord) .. " hashSize=" .. tostring(actualSize)
	end
	if n == "SETLIST" then
		return "index=" .. tostring(auxWord)
	end
	if n == "FASTCALL3" then
		local r2 = bit_band(auxWord, 0xFF)
		local r3 = bit_band(bit_rshift(auxWord, 8), 0xFF)
		return reg(r2) .. ", " .. reg(r3)
	end
	if n == "FASTCALL2" or n == "FASTCALL2K" then
		return "arg=" .. tostring(bit_band(auxWord, 0xFF))
	end
	if n == "FORGLOOP" then
		local varCount = bit_band(auxWord, 0xFF)
		local ipairsFlag = bit_rshift(auxWord, 31)
		return "vars=" .. tostring(varCount) .. " ipairs=" .. tostring(ipairsFlag)
	end
	if n == "JUMPXEQKB" then
		local boolVal = bit_band(auxWord, 0x1)
		local notFlag = bit_rshift(auxWord, 31)
		return "bool=" .. tostring(boolVal) .. " not=" .. tostring(notFlag)
	end
	if n == "JUMPXEQKN" or n == "JUMPXEQKS" or n == "JUMPXEQKNIL" then
		local notFlag = bit_rshift(auxWord, 31)
		local idx = bit_band(auxWord, 0x00FFFFFF)
		local ref = idx
		if n == "JUMPXEQKS" then
			local s = resolveConstString(constants, idx)
			ref = s and string_format("%q", s) or ("K[" .. tostring(idx) .. "]")
		elseif n == "JUMPXEQKN" then
			local c = constants and constants[idx + 1]
			ref = (c and c.type == "number") and tostring(c.value) or ("K[" .. tostring(idx) .. "]")
		else
			ref = "K[" .. tostring(idx) .. "]"
		end
		return ref .. " not=" .. tostring(notFlag)
	end
	if n == "GETUDATAKS" or n == "SETUDATAKS" or n == "NAMECALLUDATA" then
		local kv = bit_band(auxWord, 0xFFFF)
		local slot = bit_rshift(auxWord, 16)
		local s = resolveConstString(constants, kv)
		local ref = s and string_format("%q", s) or ("K[" .. tostring(kv) .. "]")
		return ref .. " slot=" .. tostring(slot)
	end
	if n == "CALLFB" then
		return "feedback=" .. string_format("0x%08X", auxWord)
	end
	if n == "CMPPROTO" then
		return "proto=" .. tostring(auxWord)
	end
	return string_format("0x%08X", auxWord)
end
local luaKeywords = {
	["and"] = true, ["break"] = true, ["do"] = true, ["else"] = true, ["elseif"] = true,
	["end"] = true, ["false"] = true, ["for"] = true, ["function"] = true, ["if"] = true,
	["in"] = true, ["local"] = true, ["nil"] = true, ["not"] = true, ["or"] = true,
	["repeat"] = true, ["return"] = true, ["then"] = true, ["true"] = true,
	["until"] = true, ["while"] = true,
}
local function isValidIdentifier(s)
	return type(s) == "string" and s:match("^[%a_][%w_]*$") ~= nil and not luaKeywords[s]
end
local function formatGlobalRef(s)
	if isValidIdentifier(s) then
		return s
	end
	return "_G[" .. string_format("%q", s or "") .. "]"
end
local function formatFieldAccess(base, key)
	if isValidIdentifier(key) then
		return base .. "." .. key
	end
	return base .. "[" .. string_format("%q", key or "") .. "]"
end
local function formatPseudo(insn, auxWord, strings, constants)
	local n = insn.name
	local A = insn.A or 0
	local B = insn.B or 0
	local C = insn.C or 0
	local D = insn.D
	local E = insn.E
	if n == "NOP" then
		return ""
	elseif n == "BREAK" then
		return ""
	elseif n == "LOADNIL" then
		return reg(A) .. " = nil"
	elseif n == "LOADB" then
		return reg(A) .. " = " .. ((B ~= 0) and "true" or "false") .. "  ; jump " .. tostring(C)
	elseif n == "LOADN" then
		return reg(A) .. " = " .. tostring(D)
	elseif n == "LOADK" then
		return reg(A) .. " = K[" .. tostring(D) .. "]"
	elseif n == "MOVE" then
		return reg(A) .. " = " .. reg(B)
	elseif n == "GETGLOBAL" then
		return reg(A) .. " = _G[" .. tostring(decodeAux(insn, auxWord or 0, strings, constants) or "?") .. "]  ; slot=" .. tostring(C)
	elseif n == "SETGLOBAL" then
		return "_G[" .. tostring(decodeAux(insn, auxWord or 0, strings, constants) or "?") .. "] = " .. reg(A) .. "  ; slot=" .. tostring(C)
	elseif n == "GETUPVAL" then
		return reg(A) .. " = UPVAL[" .. tostring(B) .. "]"
	elseif n == "SETUPVAL" then
		return "UPVAL[" .. tostring(B) .. "] = " .. reg(A)
	elseif n == "CLOSEUPVALS" then
		return "close_upvalues_from(" .. reg(A) .. ")"
	elseif n == "GETIMPORT" then
		return reg(A) .. " = " .. tostring(decodeAux(insn, auxWord or 0, strings, constants) or "?")
	elseif n == "GETTABLE" then
		return reg(A) .. " = " .. reg(B) .. "[" .. reg(C) .. "]"
	elseif n == "SETTABLE" then
		return reg(A) .. "[" .. reg(C) .. "] = " .. reg(B)
	elseif n == "GETTABLEKS" then
		return reg(A) .. " = " .. reg(B) .. "[" .. tostring(decodeAux(insn, auxWord or 0, strings, constants) or "?") .. "]  ; slot=" .. tostring(C)
	elseif n == "SETTABLEKS" then
		return reg(B) .. "[" .. tostring(decodeAux(insn, auxWord or 0, strings, constants) or "?") .. "] = " .. reg(A) .. "  ; slot=" .. tostring(C)
	elseif n == "GETTABLEN" then
		return reg(A) .. " = " .. reg(B) .. "[" .. tostring(C + 1) .. "]"
	elseif n == "SETTABLEN" then
		return reg(B) .. "[" .. tostring(C + 1) .. "] = " .. reg(A)
	elseif n == "NEWCLOSURE" then
		return reg(A) .. " = closure(proto=" .. tostring(D) .. ")"
	elseif n == "NAMECALL" then
		return reg(A) .. " = namecall(" .. reg(B) .. ", " .. tostring(decodeAux(insn, auxWord or 0, strings, constants) or "?") .. ")  ; slot=" .. tostring(C)
	elseif n == "CALL" then
		local args = {}
		if B > 1 then
			for i = 1, B - 1 do
				args[#args + 1] = reg(A + i)
			end
		end
		local argsStr = #args > 0 and table_concat(args, ", ") or ""
		return reg(A) .. "(" .. argsStr .. ")  ; B=" .. tostring(B) .. " C=" .. tostring(C)
	elseif n == "RETURN" then
		local returns = {}
		if B > 0 then
			for i = 0, B - 1 do
				returns[#returns + 1] = reg(A + i)
			end
		end
		local returnsStr = #returns > 0 and table_concat(returns, ", ") or ""
		return "return " .. returnsStr .. "  ; count=" .. tostring(B)
	elseif n == "JUMP" or n == "JUMPBACK" or n == "JUMPX" then
		return n .. " " .. tostring(D or E)
	elseif n == "JUMPIF" or n == "JUMPIFNOT" then
		return n .. " " .. reg(A) .. " " .. tostring(D)
	elseif n == "JUMPIFEQ" then
		return "if " .. reg(A) .. " == " .. tostring(decodeAux(insn, auxWord or 0, strings, constants) or "?") .. " then"
	elseif n == "JUMPIFNOTEQ" then
		return "if " .. reg(A) .. " ~= " .. tostring(decodeAux(insn, auxWord or 0, strings, constants) or "?") .. " then"
	elseif n == "JUMPIFLE" then
		return "if " .. reg(A) .. " <= " .. tostring(decodeAux(insn, auxWord or 0, strings, constants) or "?") .. " then"
	elseif n == "JUMPIFLT" then
		return "if " .. reg(A) .. " < " .. tostring(decodeAux(insn, auxWord or 0, strings, constants) or "?") .. " then"
	elseif n == "JUMPIFNOTLE" then
		return "if " .. reg(A) .. " > " .. tostring(decodeAux(insn, auxWord or 0, strings, constants) or "?") .. " then"
	elseif n == "JUMPIFNOTLT" then
		return "if " .. reg(A) .. " >= " .. tostring(decodeAux(insn, auxWord or 0, strings, constants) or "?") .. " then"
	elseif n == "ADD" or n == "SUB" or n == "MUL" or n == "DIV" or n == "MOD" or n == "POW"
		or n == "ADDK" or n == "SUBK" or n == "MULK" or n == "DIVK" or n == "MODK" or n == "POWK"
		or n == "AND" or n == "OR" or n == "ANDK" or n == "ORK"
		or n == "SUBRK" or n == "DIVRK" or n == "IDIV" or n == "IDIVK" then
		return reg(A) .. " = " .. reg(B) .. " " .. n .. " " .. reg(C)
	elseif n == "CONCAT" then
		return reg(A) .. " = concat(" .. reg(B) .. ", " .. reg(C) .. ")"
	elseif n == "NOT" then
		return reg(A) .. " = not " .. reg(B)
	elseif n == "MINUS" then
		return reg(A) .. " = -" .. reg(B)
	elseif n == "LENGTH" then
		return reg(A) .. " = #" .. reg(B)
	elseif n == "NEWTABLE" then
		return reg(A) .. " = {}"
	elseif n == "DUPTABLE" then
		return reg(A) .. " = dup_template(K[" .. tostring(D) .. "])"
	elseif n == "SETLIST" then
		return "setlist " .. reg(A) .. " from " .. reg(B) .. " count=" .. tostring(C) .. " " .. tostring(decodeAux(insn, auxWord or 0, strings, constants) or "?")
	elseif n == "FORNPREP" or n == "FORNLOOP" or n == "FORGPREP" or n == "FORGPREP_INEXT" or n == "FORGPREP_NEXT" then
		return n .. " " .. reg(A) .. " " .. tostring(D)
	elseif n == "FORGLOOP" then
		return "FORGLOOP " .. reg(A) .. " " .. tostring(D) .. " " .. tostring(decodeAux(insn, auxWord or 0, strings, constants) or "?")
	elseif n == "FASTCALL" then
		return "FASTCALL builtin=" .. tostring(A) .. " jump=" .. tostring(C)
	elseif n == "FASTCALL1" then
		return "FASTCALL1 builtin=" .. tostring(A) .. " arg=" .. tostring(B) .. " jump=" .. tostring(C)
	elseif n == "FASTCALL2" or n == "FASTCALL2K" then
		return n .. " builtin=" .. tostring(A) .. " arg1=" .. tostring(B) .. " jump=" .. tostring(C) .. " " .. tostring(decodeAux(insn, auxWord or 0, strings, constants) or "?")
	elseif n == "FASTCALL3" then
		return "FASTCALL3 builtin=" .. tostring(A) .. " arg1=" .. tostring(B) .. " jump=" .. tostring(C) .. " " .. tostring(decodeAux(insn, auxWord or 0, strings, constants) or "?")
	elseif n == "FASTPCALL" then
		local protectedName = (A == 0 and "pcall") or (A == 1 and "xpcall") or ("protected_fn_" .. tostring(A))
		return "FASTPCALL function=" .. protectedName .. " explicitArgs=" .. tostring(B) .. " jump=" .. tostring(C) .. " (fallback CALL follows)"
	elseif n == "NATIVECALL" then
		return "NATIVECALL"
	elseif n == "GETVARARGS" then
		return reg(A) .. " = varargs(" .. tostring(B) .. ")"
	elseif n == "DUPCLOSURE" then
		return reg(A) .. " = dupclosure(proto=" .. tostring(D) .. ")"
	elseif n == "PREPVARARGS" then
		return "prepvarargs " .. tostring(A)
	elseif n == "LOADKX" then
		return reg(A) .. " = K[" .. tostring(auxWord or 0) .. "]"
	elseif n == "COVERAGE" then
		return "coverage " .. tostring(E)
	elseif n == "CAPTURE" then
		return "CAPTURE type=" .. tostring(A) .. " src=" .. tostring(B)
	elseif n == "JUMPXEQKNIL" or n == "JUMPXEQKB" or n == "JUMPXEQKN" or n == "JUMPXEQKS" then
		return n .. " " .. reg(A) .. " " .. tostring(D) .. " " .. tostring(decodeAux(insn, auxWord or 0, strings, constants) or "?")
	elseif n == "GETUDATAKS" or n == "SETUDATAKS" or n == "NAMECALLUDATA" then
		return n .. " " .. reg(A) .. " " .. tostring(decodeAux(insn, auxWord or 0, strings, constants) or "?")
	elseif n == "NEWCLASSMEMBER" then
		return "NEWCLASSMEMBER " .. reg(A) .. " B=" .. tostring(B) .. " C=" .. reg(C) .. " " .. tostring(decodeAux(insn, auxWord or 0, strings, constants) or "?")
	elseif n == "CALLFB" then
		return "CALLFB " .. reg(A) .. " B=" .. tostring(B) .. " C=" .. tostring(C) .. " " .. tostring(decodeAux(insn, auxWord or 0, strings, constants) or "?")
	elseif n == "CMPPROTO" then
		return "CMPPROTO " .. reg(A) .. " jump=" .. tostring(D) .. " " .. tostring(decodeAux(insn, auxWord or 0, strings, constants) or "?")
	end
	return n
end
-- ===== Structured lifter ==================================================
-- Registers -> expressions, with data-flow analysis deciding what is a
-- temporary (inlined) and what is a real local. Calls are never dropped.
local disassemble

local ARITH = {ADD={"+",5}, SUB={"-",5}, MUL={"*",6}, DIV={"/",6}, MOD={"%",6}, POW={"^",8}, IDIV={"//",6}}
local COND = {JUMPIF=true, JUMPIFNOT=true, JUMPIFEQ=true, JUMPIFLE=true, JUMPIFLT=true, JUMPIFNOTEQ=true,
    JUMPIFNOTLE=true, JUMPIFNOTLT=true, JUMPXEQKNIL=true, JUMPXEQKB=true, JUMPXEQKN=true, JUMPXEQKS=true}
local ALIAS = {CALLFB="CALL", GETUDATAKS="GETTABLEKS", SETUDATAKS="SETTABLEKS", NAMECALLUDATA="NAMECALL"}
local SILENT = {NOP=true, BREAK=true, PREPVARARGS=true, CLOSEUPVALS=true, COVERAGE=true, NATIVECALL=true,
    CAPTURE=true, FASTCALL=true, FASTCALL1=true, FASTCALL2=true, FASTCALL2K=true, FASTCALL3=true, FASTPCALL=true}

local function quote(s)
    return '"' .. (s:gsub('[%c\\"]', function(c)
        if c == "\n" then return "\\n" elseif c == "\r" then return "\\r" elseif c == "\t" then return "\\t"
        elseif c == "\\" then return "\\\\" elseif c == '"' then return '\\"' end
        return string_format("\\%03d", string_byte(c))
    end)) .. '"'
end
local function numberText(n)
    if n ~= n then return "0/0" end
    if n == math.huge then return "math.huge" elseif n == -math.huge then return "-math.huge" end
    if n == math.floor(n) and math.abs(n) < 1e15 then return string_format("%.0f", n) end
    local s = string_format("%.15g", n)
    if tonumber(s) ~= n then s = string_format("%.17g", n) end
    return s
end
local function atom(s, hint) return {s = s, p = 10, hint = hint} end
local function lit(s) return {s = s, p = 10, lit = true, pure = true} end
local function wrap(e, min) if e.p < min then return "(" .. e.s .. ")" end return e.s end
local function prefix(e) if e.lit or e.p < 10 or e.isTable or e.isFn then return "(" .. e.s .. ")" end return e.s end
local function field(obj, key)
    if isValidIdentifier(key) then return atom(prefix(obj) .. "." .. key, key) end
    return atom(prefix(obj) .. "[" .. quote(key) .. "]")
end
local function binary(op, p, a, b)
    local right = op == ".." or op == "^"
    return {s = wrap(a, right and p + 1 or p) .. " " .. op .. " " .. wrap(b, right and p or p + 1), p = p}
end
local function logic(op, a, b)
    local p = op == "or" and 1 or 2
    return {s = wrap(a, p) .. " " .. op .. " " .. wrap(b, p), p = p, logic = {op, a, b}}
end
local FLIP = {["<"] = ">", ["<="] = ">=", [">"] = "<", [">="] = "<=", ["=="] = "==", ["~="] = "~="}
local function compare(op, a, b)
    if a.lit and not b.lit then a, b, op = b, a, FLIP[op] end
    local e = binary(op, 3, a, b)
    e.cmp = {op, a, b}
    return e
end
local function negate(e)
    if e.cmp and e.cmp[1] == "==" then return compare("~=", e.cmp[2], e.cmp[3]) end
    if e.cmp and e.cmp[1] == "~=" then return compare("==", e.cmp[2], e.cmp[3]) end
    if e.inner then return e.inner end
    if e.logic then return logic(e.logic[1] == "and" and "or" or "and", negate(e.logic[2]), negate(e.logic[3])) end
    return {s = "not " .. wrap(e, 7), p = 7, inner = e}
end
local function identifierFrom(s)
    if not s then return nil end
    s = tostring(s):gsub("[^%w_]", "_")
    if s:match("^%d") then s = "_" .. s end
    if s ~= "" and #s <= 40 and isValidIdentifier(s) then return s end
    return nil
end
local function constString(proto, idx)
    return resolveConstString(proto.constants, idx) or ("K" .. tostring(idx))
end
local function constExpr(proto, idx)
    local c = proto.constants[idx + 1]
    if not c then return atom("nil --[[velox_diagnostic: missing constant]]") end
    if c.type == "string" then return lit(quote(c.value)) end
    if c.type == "number" or c.type == "integer" then
        local e = lit(numberText(c.value))
        if c.value < 0 then e.p = 7 end
        return e
    end
    if c.type == "boolean" or c.type == "nil" then return lit(tostring(c.value)) end
    if c.type == "import" then return atom(c.value) end
    return atom(formatConstLiteral(proto.constants, idx) or "nil --[[velox_diagnostic: unsupported constant]]")
end
local function importParts(proto, aux)
    local parts = {}
    for j = 1, bit_rshift(aux, 30) do
        parts[j] = constString(proto, bit_band(bit_rshift(aux, 30 - j * 10), 1023))
    end
    return parts
end

-- ---- analysis -----------------------------------------------------------
local function analyse(proto)
    local code, order, prev = {}, {}, {}
    local last
    for _, data in ipairs(proto.instructions) do
        local i = data.insn
        local pc = data.wordPc - 1
        local n = ALIAS[i.name] or i.name
        local o = {n = n, A = i.A or 0, B = i.B or 0, C = i.C or 0, D = i.D or 0, E = i.E or 0,
            aux = data.aux or 0, pc = pc, nxt = pc + (data.meta.aux and 2 or 1)}
        if i.name == "GETUDATAKS" or i.name == "SETUDATAKS" or i.name == "NAMECALLUDATA" then
            o.aux = bit_band(o.aux, 0xFFFF)
        end
        if COND[n] or n == "JUMP" or n == "JUMPBACK" or n:sub(1, 3) == "FOR" then o.target = pc + 1 + o.D
        elseif n == "JUMPX" then o.target = pc + 1 + o.E end
        code[pc] = o
        order[#order + 1] = o
        prev[pc] = last
        last = pc
    end
    prev[proto.instructionCount] = last

    -- "a == b" used as a value compiles to jump + two LOADB
    for _, o in ipairs(order) do
        if COND[o.n] and code[o.pc] then
            local f = code[o.nxt]
            local t = f and code[f.nxt]
            if f and t and f.n == "LOADB" and t.n == "LOADB" and f.C == 1 and f.A == t.A and f.B ~= t.B
                and o.target == t.pc then
                o.bool = {reg = f.A, whenJump = t.B ~= 0}
                code[f.pc], code[t.pc] = nil, nil
                o.nxt, o.target = t.nxt, nil
            end
        end
    end

    local top = 0
    local leaders = {}
    for _, o in ipairs(order) do
        if code[o.pc] == o then
            local n, A, B, C = o.n, o.A, o.B, o.C
            local reads, writes = {}, {}
            local function R(a, b) for r = a, b or a do reads[r] = (reads[r] or 0) + 1 end end
            local function W(a, b) for r = a, b or a do writes[r] = true end end
            if o.bool then
                R(A)
                if o.n:sub(1, 6) == "JUMPIF" and n ~= "JUMPIF" and n ~= "JUMPIFNOT" then R(o.aux) end
                W(o.bool.reg)
            elseif COND[n] then
                R(A)
                if n:sub(1, 6) == "JUMPIF" and n ~= "JUMPIF" and n ~= "JUMPIFNOT" then R(o.aux) end
            elseif n == "MOVE" or n == "NOT" or n == "MINUS" or n == "LENGTH" or n == "GETTABLEKS" or n == "GETTABLEN" then R(B) W(A)
            elseif ARITH[n] or n == "AND" or n == "OR" or n == "GETTABLE" then R(B) R(C) W(A)
            elseif ARITH[n:sub(1, -2)] or n == "ANDK" or n == "ORK" then R(B) W(A)
            elseif n == "SUBRK" or n == "DIVRK" then R(C) W(A)
            elseif n == "CONCAT" then R(B, C) W(A)
            elseif n == "SETTABLE" then R(A) R(B) R(C)
            elseif n == "SETTABLEKS" or n == "SETTABLEN" then R(A) R(B)
            elseif n == "SETGLOBAL" or n == "SETUPVAL" then R(A)
            elseif n == "NAMECALL" then R(B) W(A, A + 1)
            elseif n == "CALL" then
                R(A, B > 0 and A + B - 1 or top - 1)
                if C > 1 then W(A, A + C - 2) end
                o.clobber = A
                if C == 0 then top = A end
            elseif n == "RETURN" then R(A, B > 0 and A + B - 2 or top - 1)
            elseif n == "SETLIST" then R(A) R(B, C > 0 and B + C - 2 or top - 1)
            elseif n == "GETVARARGS" then
                if B > 0 then W(A, A + B - 2) else top = A end
            elseif n == "CAPTURE" then if A <= 1 then R(B) end
            elseif n == "FORNPREP" then R(A, A + 2) W(A + 2)
            elseif n:sub(1, 8) == "FORGPREP" then
                R(A, A + 2)
                local l = code[o.target]
                W(A + 3, A + 2 + (l and bit_band(l.aux, 0xFF) or 0))
            elseif n == "LOADNIL" or n == "LOADB" or n == "LOADN" or n == "LOADK" or n == "LOADKX"
                or n == "GETGLOBAL" or n == "GETUPVAL" or n == "GETIMPORT" or n == "NEWTABLE"
                or n == "DUPTABLE" or n == "NEWCLOSURE" or n == "DUPCLOSURE" then W(A)
            end
            o.reads, o.writes = reads, writes

            if n == "JUMP" or n == "JUMPBACK" or n == "JUMPX" or n:sub(1, 8) == "FORGPREP" then o.succ = {o.target}
            elseif n == "RETURN" then o.succ = {}
            elseif o.target then o.succ = {o.nxt, o.target}
            else o.succ = {o.nxt} end
            if o.target then leaders[o.target] = true leaders[o.nxt] = true end
            if n == "RETURN" then leaders[o.nxt] = true end
        end
    end

    local block, id = {}, 0
    for _, o in ipairs(order) do
        if code[o.pc] == o then
            if leaders[o.pc] then id = id + 1 end
            block[o.pc] = id
        end
    end

    local defs, defAt, useDef = {}, {}, {}
    local function addDef(pc, reg)
        local d = {pc = pc, reg = reg, uses = {}, count = 0}
        d.parent = d
        defs[#defs + 1] = d
        defAt[pc * 256 + reg] = d
    end
    for r = 0, proto.parameterCount - 1 do addDef(-1, r) end
    for _, o in ipairs(order) do
        if code[o.pc] == o then
            local list = {}
            for r in pairs(o.writes) do list[#list + 1] = r end
            table.sort(list)
            for _, r in ipairs(list) do addDef(o.pc, r) end
        end
    end
    local function find(d)
        while d.parent ~= d do d.parent = d.parent.parent d = d.parent end
        return d
    end
    local function union(a, b) a, b = find(a), find(b) if a ~= b then b.parent = a end end

    for _, d in ipairs(defs) do
        local stack, seen = {}, {}
        if d.pc < 0 then stack[1] = 0 else for _, s in ipairs(code[d.pc].succ) do stack[#stack + 1] = s end end
        while #stack > 0 do
            local q = table.remove(stack)
            local o = code[q]
            if o and not seen[q] then
                seen[q] = true
                local c = o.reads[d.reg]
                if c then
                    d.count = d.count + c
                    d.uses[#d.uses + 1] = o
                    local key = q * 256 + d.reg
                    if useDef[key] then union(useDef[key], d) else useDef[key] = d end
                end
                if not (o.writes[d.reg] or (o.clobber and d.reg >= o.clobber)) then
                    for _, s in ipairs(o.succ) do stack[#stack + 1] = s end
                end
            end
        end
    end

    -- table constructors: stores that belong to the literal
    for _, o in ipairs(order) do
        if code[o.pc] == o and (o.n == "NEWTABLE" or o.n == "DUPTABLE") then
            local A, q, d = o.A, o.nxt, defAt[o.pc * 256 + o.A]
            while code[q] and block[q] == block[o.pc] do
                local s = code[q]
                local store = ((s.n == "SETTABLEKS" or s.n == "SETTABLEN") and s.B == A and s.A ~= A)
                    or (s.n == "SETTABLE" and s.B == A and s.A ~= A and s.C ~= A)
                    or (s.n == "SETLIST" and s.A == A)
                if store then
                    s.fill = A
                    o.lastFill = q
                    d.count = d.count - 1
                else
                    local isStore = s.n:sub(1, 8) == "SETTABLE" or s.n == "SETLIST"
                    local nested = isStore and (s.n == "SETLIST" and s.A or s.B) > A
                    local stop = s.reads[A] or s.target or s.n == "SETGLOBAL" or s.n == "SETUPVAL"
                        or (isStore and not nested) or (s.n == "CALL" and s.C == 1)
                    for r in pairs(s.writes) do if r <= A then stop = true end end
                    if stop then break end
                end
                q = s.nxt
            end
        end
    end

    -- a variable captured by reference stays one variable
    for _, o in ipairs(order) do
        if code[o.pc] == o and o.n == "CAPTURE" and o.A == 1 then
            local d = useDef[o.pc * 256 + o.B]
            if d then
                local close = proto.instructionCount
                for _, c in ipairs(order) do
                    if c.pc > o.pc and c.n == "CLOSEUPVALS" and c.A <= o.B then close = c.pc break end
                end
                for _, other in ipairs(defs) do
                    if other.reg == o.B and other.pc > d.pc and other.pc < close then union(d, other) end
                end
            end
        end
    end

    local webs = {}
    for _, d in ipairs(defs) do
        local root = find(d)
        local w = root.web
        if not w then
            w = {reg = d.reg, ndefs = 0, occ = {}}
            root.web = w
            webs[#webs + 1] = w
        end
        d.web = w
        w.ndefs = w.ndefs + 1
        if d.pc >= 0 then w.occ[#w.occ + 1] = d.pc else w.param = true end
        for _, u in ipairs(d.uses) do
            if u.fill ~= d.reg then w.occ[#w.occ + 1] = u.pc end
        end
        local limit = 0
        if d.pc >= 0 then
            local o = code[d.pc]
            limit = o.lastFill and code[o.lastFill].nxt or o.nxt
            while code[limit] and code[limit].n == "CAPTURE" do limit = code[limit].nxt end
        end
        for _, l in ipairs(proto.locals) do
            local after = d.pc < 0 and l.startPc == 0 or (d.pc >= 0 and l.startPc > d.pc and l.startPc <= limit)
            if l.register == d.reg and l.name and after then w.debug = l.name end
        end
    end
    for _, d in ipairs(defs) do
        if d.pc >= 0 then
            local use, n = nil, 0
            for _, u in ipairs(d.uses) do
                if u.fill ~= d.reg then use, n = u, n + 1 end
            end
            d.inline = d.web.ndefs == 1 and n == 1 and d.count == 1 and not d.web.debug
                and block[use.pc] == block[d.pc] and use.n ~= "MOVE" and use.n ~= "CAPTURE"
            if code[d.pc].n == "NAMECALL" then d.inline = true end
            if d.inline then d.web.inlined = true end
        end
    end

    local loops = {}
    for _, o in ipairs(order) do
        if code[o.pc] == o and (o.n == "JUMPBACK" or (o.n == "JUMPX" and o.E < 0)) then
            loops[o.target] = loops[o.target] or {}
            table.insert(loops[o.target], 1, o.pc) -- outermost latch first
        end
    end
    return code, prev, defAt, useDef, webs, loops
end

-- ---- emission -----------------------------------------------------------
local function render(nodes, depth, lines)
    local pad = string_rep("    ", depth)
    local function put(text)
        for line in (text .. "\n"):gmatch("(.-)\n") do lines[#lines + 1] = pad .. line end
    end
    for _, node in ipairs(nodes) do
        if type(node) == "string" then
            put(node)
        elseif node.kind == "loop" then
            put(node.head)
            render(node.body, depth + 1, lines)
            put(node.tail or "end")
        else
            local cond, yes, no = node.cond, node.yes, node.no
            if #yes == 0 and no and #no > 0 then cond, yes, no = negate(cond), no, nil end
            if no and #no == 0 then no = nil end
            local name, rhs
            if not no and #yes == 1 and type(yes[1]) == "string" then
                name, rhs = yes[1]:match("^([%a_][%w_]*) = ([^\n]+)$")
            end
            local op = name and ((cond.s == name and "and") or (cond.inner and cond.inner.s == name and "or"))
            if op then
                if rhs:find(" or ", 1, true) or rhs:find(" and ", 1, true) then rhs = "(" .. rhs .. ")" end
                put(name .. " = " .. name .. " " .. op .. " " .. rhs)
            else
                put("if " .. cond.s .. " then")
                render(yes, depth + 1, lines)
                while no and #no == 1 and type(no[1]) == "table" and no[1].kind == "if" do
                    local nested = no[1]
                    put("elseif " .. nested.cond.s .. " then")
                    render(nested.yes, depth + 1, lines)
                    no = nested.no
                end
                if no and #no > 0 then
                    put("else")
                    render(no, depth + 1, lines)
                end
                put("end")
            end
        end
    end
    return lines
end

local function lift(proto, decoded, upNames, used)
    local code, prev, defAt, useDef, webs, loops = analyse(proto)
    local out, pending, seq = {}, {}, 0
    local top, multi, capture
    local entered = {}

    local function emit(x)
        if type(x) == "string" and x:sub(1, 1) == "(" then x = ";" .. x end
        out[#out + 1] = x
    end
    local function unique(base)
        local name, i = base, 1
        while used[name] do i = i + 1 name = base .. "_" .. i end
        used[name] = true
        return name
    end
    local function nameOf(w, hint)
        if not w.name then
            w.name = unique(w.debug or (w.ndefs == 1 and identifierFrom(hint)) or ("v" .. w.reg))
        end
        return w.name
    end
    local params = {}
    for r = 0, proto.parameterCount - 1 do
        local w = defAt[-256 + r].web
        w.name = unique(w.debug or ("p" .. (r + 1)))
        w.declared = true
        params[#params + 1] = w.name
    end
    if proto.isVararg then params[#params + 1] = "..." end

    local function finalize(e)
        if not e.isTable then return e end
        local parts, length = {}, 0
        for i, entry in ipairs(e.entries) do
            parts[i] = entry.k and (entry.k .. " = " .. entry.v) or entry.v
            length = length + #parts[i]
        end
        if length > 72 or #parts > 8 then
            e.s = "{\n    " .. table_concat(parts, ",\n"):gsub("\n", "\n    ") .. "\n}"
        else
            e.s = "{" .. table_concat(parts, ", ") .. "}"
        end
        return e
    end
    local function materialize(d, e)
        finalize(e)
        local w = d.web
        local name = nameOf(w, e.hint)
        if e.isFn and not w.declared then emit("local function " .. name .. e.fn)
        elseif w.declared then emit(name .. " = " .. e.s)
        else emit("local " .. name .. " = " .. e.s) end
        w.declared = true
    end
    local function flush()
        local list = {}
        for r, e in pairs(pending) do
            if not e.pure and not e.method then list[#list + 1] = {r = r, e = e} end
        end
        table.sort(list, function(a, b) return a.e.seq < b.e.seq end)
        for _, item in ipairs(list) do
            pending[item.r] = nil
            materialize(item.e.def, item.e)
        end
    end
    local function stmt(text) flush() emit(text) end

    local function read(r, pc)
        local e = pending[r]
        if e then
            pending[r] = nil
            return finalize(e)
        end
        local d = useDef[pc * 256 + r]
        if d then return atom(nameOf(d.web)) end
        return atom("v" .. r .. " --[[velox_diagnostic: unknown value]]")
    end
    local function write(o, r, e)
        local d = defAt[o.pc * 256 + r]
        if not d then return end
        if capture and capture.reg == r then
            capture.value, capture.at = e, o
            return
        end
        seq = seq + 1
        e.seq, e.def = seq, d
        if d.inline or (e.isTable and o.lastFill) then
            pending[r] = e
        else
            flush()
            materialize(d, e)
        end
    end
    local function upName(i)
        return upNames[i] or ("upvalue_" .. i)
    end

    local function jumpCond(o)
        local n, pc = o.n, o.pc
        local a = read(o.A, pc)
        if n == "JUMPIF" then return a end
        if n == "JUMPIFNOT" then return negate(a) end
        if n:sub(1, 6) == "JUMPIF" then
            local b = read(o.aux, pc)
            local op = n:sub(-2) == "EQ" and (n:find("NOT") and "~=" or "==") or (n:sub(-2) == "LE" and "<=" or "<")
            local e = compare(op, a, b)
            if n:find("NOT") and op ~= "~=" then return negate(e) end
            return e
        end
        local value
        if n == "JUMPXEQKNIL" then value = lit("nil")
        elseif n == "JUMPXEQKB" then value = lit(tostring(bit_band(o.aux, 1) == 1))
        else value = constExpr(proto, bit_band(o.aux, 0xFFFFFF)) end
        local e = compare("==", a, value)
        if bit_rshift(o.aux, 31) == 1 then return negate(e) end
        return e
    end

    local execute

    local function closure(o)
        local childId
        if o.n == "NEWCLOSURE" then childId = proto.children[o.D + 1]
        else
            local c = proto.constants[o.D + 1]
            childId = c and c.value
        end
        local child = childId and decoded.protos[childId + 1]
        if not child then
            write(o, o.A, atom("nil --[[velox_missing_child_proto:]]"))
            return
        end
        local d = defAt[o.pc * 256 + o.A]
        local ups, k, q = {}, 0, o.nxt
        while code[q] and code[q].n == "CAPTURE" do
            local c = code[q]
            if c.A == 2 then
                ups[k] = upName(c.B)
            elseif c.B == o.A then
                ups[k] = nameOf(d.web, child.name or "fn")
            else
                local e = pending[c.B]
                if e then pending[c.B] = nil materialize(e.def, e) end
                local cd = useDef[c.pc * 256 + c.B]
                if cd then
                    ups[k] = nameOf(cd.web)
                    if not cd.web.declared then emit("local " .. cd.web.name) cd.web.declared = true end
                end
            end
            k, q = k + 1, c.nxt
        end
        local childUsed = {}
        for name in pairs(used) do childUsed[name] = true end
        local body, childParams = lift(child, decoded, ups, childUsed)
        local head = "(" .. table_concat(childParams, ", ") .. ")"
        local fn = #body == 0 and (head .. " end")
            or (head .. "\n" .. table_concat(render(body, 1, {}), "\n") .. "\nend")
        write(o, o.A, {s = "function" .. fn, fn = fn, isFn = true, p = 10, hint = child.name or "fn"})
    end

    local function call(o)
        local A, B, C, pc = o.A, o.B, o.C, o.pc
        local head = pending[A]
        local method = head and head.method
        local first = method and A + 2 or A + 1
        local stopReg = B > 0 and A + B - 1 or (top and top.reg - 1 or A)
        local lastSeq = 0
        for r = first, stopReg do
            local e = pending[r]
            if e and not e.pure then
                if e.seq < lastSeq then flush() break end
                lastSeq = e.seq
            end
        end
        local callee
        if method then
            pending[A] = nil
            callee = head
        else
            callee = read(A, pc)
        end
        local args, raw = {}, {}
        for r = first, stopReg do
            local e = read(r, pc)
            args[#args + 1], raw[#raw + 1] = e.s, e
        end
        if B == 0 and top then args[#args + 1] = top.e.s top = nil end
        local argText = table_concat(args, ", ")
        local text, hint
        if method then
            if isValidIdentifier(head.method) then
                text = prefix(head.obj) .. ":" .. head.method .. "(" .. argText .. ")"
            else
                text = field(head.obj, head.method).s .. "(" .. head.obj.s .. (argText ~= "" and ", " or "") .. argText .. ")"
            end
        else
            text = prefix(callee) .. "(" .. argText .. ")"
        end
        local firstString = raw[1] and raw[1].lit and raw[1].s:match('^"(.*)"$')
        if method == "GetService" or method == "WaitForChild" or method == "FindFirstChild" then hint = firstString
        elseif callee.s == "require" and raw[1] then hint = raw[1].s:match("([%a_][%w_]*)[^%w_]*$")
        elseif callee.s == "Instance.new" and firstString then hint = firstString:lower() end

        if C == 0 then
            top = {reg = A, e = atom(text)}
        elseif C == 1 then
            stmt(text)
        elseif C == 2 then
            local d = defAt[pc * 256 + A]
            if d and d.count == 0 then stmt(text) else write(o, A, atom(text, hint)) end
        else
            local after = code[o.nxt]
            if after and after.n:sub(1, 8) == "FORGPREP" and after.A == A then
                multi = {reg = A, s = text}
                return
            end
            flush()
            local names, fresh = {}, true
            for r = A, A + C - 2 do
                local d = defAt[pc * 256 + r]
                names[#names + 1] = (d.count == 0 and d.web.ndefs == 1) and "_" or nameOf(d.web)
                if d.web.declared then fresh = false end
            end
            if not fresh then
                for r = A, A + C - 2 do
                    local w = defAt[pc * 256 + r].web
                    if w.name and not w.declared then emit("local " .. w.name) end
                end
            end
            for r = A, A + C - 2 do defAt[pc * 256 + r].web.declared = true end
            emit((fresh and "local " or "") .. table_concat(names, ", ") .. " = " .. text)
        end
    end

    local function addEntry(t, key, value)
        if key and t.keys[key] then
            t.entries[t.keys[key]].v = value
        else
            t.entries[#t.entries + 1] = {k = key, v = value}
            if key then t.keys[key] = #t.entries end
        end
    end
    local function finishFill(o)
        local t = pending[o.fill]
        if t and t.def and code[t.def.pc].lastFill == o.pc and not t.def.inline then
            pending[o.fill] = nil
            flush()
            materialize(t.def, t)
        end
    end

    local function store(o, keyText, keyName, keyExpr)
        local value = read(o.A, o.pc)
        local t = o.fill and pending[o.B]
        if t and t.isTable then
            addEntry(t, keyText, value.s)
            finishFill(o)
            return
        end
        local obj = read(o.B, o.pc)
        if keyName and value.isFn and obj.s:match("^[%a_][%w_%.]*$") then
            stmt("function " .. obj.s .. "." .. keyName .. value.fn)
        elseif keyExpr then
            stmt(prefix(obj) .. "[" .. keyExpr.s .. "] = " .. value.s)
        else
            stmt(field(obj, constString(proto, o.aux)).s .. " = " .. value.s)
        end
    end

    execute = function(o, stop)
        local n, A, B, C, pc = o.n, o.A, o.B, o.C, o.pc
        if o.bool then
            local e = jumpCond(o)
            if not o.bool.whenJump then e = negate(e) end
            write(o, o.bool.reg, e)
        elseif SILENT[n] then return
        elseif n == "LOADNIL" then write(o, A, lit("nil"))
        elseif n == "LOADB" then
            write(o, A, lit(tostring(B ~= 0)))
            if C > 0 then stmt("-- velox_diagnostic: boolean skip not reconstructed") end
        elseif n == "LOADN" then write(o, A, lit(tostring(o.D)))
        elseif n == "LOADK" then write(o, A, constExpr(proto, o.D))
        elseif n == "LOADKX" then write(o, A, constExpr(proto, o.aux))
        elseif n == "MOVE" then
            if A == B then return end
            local e = {}
            for key, value in pairs(read(B, pc)) do e[key] = value end
            e.pure = e.lit
            write(o, A, e)
        elseif n == "GETGLOBAL" then
            local g = constString(proto, o.aux)
            write(o, A, atom(formatGlobalRef(g), g))
        elseif n == "GETIMPORT" then
            local parts = importParts(proto, o.aux)
            local e = atom(formatGlobalRef(parts[1] or "nil"), parts[1])
            for i = 2, #parts do e = field(e, parts[i]) end
            write(o, A, e)
        elseif n == "SETGLOBAL" then
            local g, value = constString(proto, o.aux), read(A, pc)
            if value.isFn and isValidIdentifier(g) then stmt("function " .. g .. value.fn)
            else stmt(formatGlobalRef(g) .. " = " .. value.s) end
        elseif n == "GETUPVAL" then write(o, A, atom(upName(B)))
        elseif n == "SETUPVAL" then stmt(upName(B) .. " = " .. read(A, pc).s)
        elseif n == "GETTABLEKS" then write(o, A, field(read(B, pc), constString(proto, o.aux)))
        elseif n == "GETTABLE" then
            local obj = read(B, pc)
            local key = read(C, pc)
            write(o, A, atom(prefix(obj) .. "[" .. key.s .. "]"))
        elseif n == "GETTABLEN" then write(o, A, atom(prefix(read(B, pc)) .. "[" .. (C + 1) .. "]"))
        elseif n == "SETTABLEKS" then
            local key = constString(proto, o.aux)
            local valid = isValidIdentifier(key)
            store(o, valid and key or ("[" .. quote(key) .. "]"), valid and key or nil)
        elseif n == "SETTABLEN" then store(o, "[" .. (C + 1) .. "]", nil, lit(tostring(C + 1)))
        elseif n == "SETTABLE" then
            local key = read(C, pc)
            store(o, "[" .. key.s .. "]", nil, key)
        elseif n == "NAMECALL" then
            local obj = read(B, pc)
            seq = seq + 1
            pending[A] = {method = constString(proto, o.aux), obj = obj, seq = seq, s = obj.s, p = 10}
        elseif n == "CALL" then call(o)
        elseif n == "RETURN" then
            local values = {}
            for r = A, (B > 0 and A + B - 2 or (top and top.reg - 1 or A - 1)) do
                values[#values + 1] = read(r, pc).s
            end
            if B == 0 and top then values[#values + 1] = top.e.s top = nil end
            if #values == 0 and o.nxt >= proto.instructionCount then flush() return end
            local text = #values == 0 and "return" or ("return " .. table_concat(values, ", "))
            if o.nxt < stop then text = "do " .. text .. " end" end
            stmt(text)
        elseif ARITH[n] then
            local a = read(B, pc)
            write(o, A, binary(ARITH[n][1], ARITH[n][2], a, read(C, pc)))
        elseif ARITH[n:sub(1, -2)] then
            local op = ARITH[n:sub(1, -2)]
            write(o, A, binary(op[1], op[2], read(B, pc), constExpr(proto, C)))
        elseif n == "SUBRK" then write(o, A, binary("-", 5, constExpr(proto, B), read(C, pc)))
        elseif n == "DIVRK" then write(o, A, binary("/", 6, constExpr(proto, B), read(C, pc)))
        elseif n == "AND" or n == "OR" then
            local a = read(B, pc)
            write(o, A, logic(n:lower(), a, read(C, pc)))
        elseif n == "ANDK" or n == "ORK" then
            write(o, A, logic(n == "ANDK" and "and" or "or", read(B, pc), constExpr(proto, C)))
        elseif n == "CONCAT" then
            local parts = {}
            for r = B, C do parts[#parts + 1] = wrap(read(r, pc), 5) end
            write(o, A, {s = table_concat(parts, " .. "), p = 4})
        elseif n == "NOT" then
            local a = read(B, pc)
            write(o, A, {s = "not " .. wrap(a, 7), p = 7, inner = a})
        elseif n == "MINUS" then
            local s = wrap(read(B, pc), 7)
            write(o, A, {s = s:sub(1, 1) == "-" and ("-(" .. s .. ")") or ("-" .. s), p = 7})
        elseif n == "LENGTH" then write(o, A, {s = "#" .. wrap(read(B, pc), 7), p = 7})
        elseif n == "NEWTABLE" or n == "DUPTABLE" then
            local t = {isTable = true, entries = {}, keys = {}, s = "{}", p = 10, hint = "tbl"}
            local shape = n == "DUPTABLE" and proto.constants[o.D + 1]
            if shape and shape.type == "table+k" then
                for _, pair in ipairs(shape.value) do
                    if pair.key and pair.value then
                        local key = tostring(pair.key.value)
                        if not isValidIdentifier(key) then key = "[" .. quote(key) .. "]" end
                        local v = pair.value
                        local text = v.type == "string" and quote(v.value)
                            or (v.type == "number" and numberText(v.value)) or tostring(v.value)
                        addEntry(t, key, text)
                    end
                end
            end
            write(o, A, t)
        elseif n == "SETLIST" then
            local values = {}
            for r = B, (C > 0 and B + C - 2 or (top and top.reg - 1 or B - 1)) do
                values[#values + 1] = read(r, pc).s
            end
            if C == 0 and top then values[#values + 1] = top.e.s top = nil end
            local t = o.fill and pending[A]
            if t and t.isTable then
                for i, v in ipairs(values) do
                    local index = o.aux + i - 1
                    addEntry(t, o.aux ~= 1 and ("[" .. index .. "]") or nil, v)
                end
                finishFill(o)
            else
                local obj = read(A, pc)
                for i, v in ipairs(values) do stmt(obj.s .. "[" .. (o.aux + i - 1) .. "] = " .. v) end
            end
        elseif n == "NEWCLOSURE" or n == "DUPCLOSURE" then closure(o)
        elseif n == "GETVARARGS" then
            if B == 0 then top = {reg = A, e = atom("...")}
            elseif B == 2 then write(o, A, {s = "...", p = 10, lit = true})
            else
                flush()
                local names = {}
                for r = A, A + B - 2 do
                    local w = defAt[pc * 256 + r].web
                    names[#names + 1] = nameOf(w)
                    w.declared = true
                end
                emit("local " .. table_concat(names, ", ") .. " = ...")
            end
        else
            stmt("-- velox_unsupported_opcode: " .. n)
        end
    end

    -- an instruction that only builds part of an expression
    local function exprOnly(o)
        if not o or (o.target and not o.bool) then return false end
        if SILENT[o.n] or o.fill then return true end
        local any = false
        for r in pairs(o.writes) do
            local d = defAt[o.pc * 256 + r]
            if not d.inline then return false end
            any = true
        end
        return any
    end
    local function chain(pc, stop)
        local jumps = {code[pc]}
        local q = code[pc].nxt
        while q < stop and code[q] and not loops[q] do
            local o = code[q]
            if COND[o.n] and not o.bool then jumps[#jumps + 1] = o
            elseif not exprOnly(o) then break end
            q = o.nxt
        end
        for n = #jumps, 1, -1 do
            local T, F, ok = jumps[n].nxt, jumps[n].target, true
            for i = 1, n - 1 do
                local t = jumps[i].target
                local good = t == F or t == T
                for k = i + 1, n - 1 do good = good or t == jumps[k].nxt end
                ok = ok and good
            end
            if ok then return jumps, n end
        end
    end
    local function evaluate(jumps, n)
        local taken = {}
        local q = jumps[1].pc
        for i = 1, n do
            while q < jumps[i].pc do
                execute(code[q], jumps[i].pc)
                q = code[q].nxt
            end
            taken[i] = jumpCond(jumps[i])
            q = jumps[i].nxt
        end
        local T, F = jumps[n].nxt, jumps[n].target
        local E = {[n] = negate(taken[n])}
        for i = n - 1, 1, -1 do
            local t, rest = jumps[i].target, E[i + 1]
            if t == F then E[i] = logic("and", negate(taken[i]), rest)
            elseif t == T then E[i] = logic("or", taken[i], rest)
            else
                for k = i + 1, n - 1 do
                    if t == jumps[k].nxt then
                        local tail = E[k + 1]
                        if rest.logic and rest.logic[1] == "and" and rest.logic[3] == tail then
                            E[i] = logic("and", logic("or", taken[i], rest.logic[2]), tail)
                        else
                            E[i] = logic("or", logic("and", taken[i], tail), logic("and", negate(taken[i]), rest))
                        end
                    end
                end
            end
        end
        return E[1]
    end

    -- pick `x` when p holds, otherwise `y`, as the shortest Luau expression
    local function choose(p, x, y)
        if p.inner or (p.cmp and p.cmp[1] == "~=") then p, x, y = negate(p), y, x end
        if p.s == x.s then return logic("or", x, y) end
        if p.s == y.s then return logic("and", y, x) end
        if x.logic and x.logic[1] == "or" and x.logic[3].s == y.s then
            return logic("or", logic("and", p, x.logic[2]), y)
        end
        if y.logic and y.logic[1] == "and" and y.logic[3].s == x.s then
            return logic("and", logic("or", p, y.logic[2]), x)
        end
        return {s = "if " .. p.s .. " then " .. x.s .. " else " .. y.s, p = 0}
    end
    local function valueExpression(pc, stop)
        local finish, q, reg, jumps, tests = code[pc].target, pc, nil, 0, false
        while q < finish do
            local o = code[q]
            if not o or (loops[q] and q ~= pc) then return nil end
            if COND[o.n] and not o.bool then
                if o.target <= q then return nil end
                jumps = jumps + 1
                if o.target > finish then finish = o.target end
                if reg and o.A == reg and o.target == finish then tests = true end
            elseif not exprOnly(o) then
                local written, count = nil, 0
                for r in pairs(o.writes) do written, count = r, count + 1 end
                if count ~= 1 or (reg and written ~= reg) then return nil end
                reg = written
            end
            q = o.nxt
        end
        if q ~= finish or finish > stop or not tests or jumps > 8 or code[pc].target >= finish then return nil end
        local last
        local function walk(at, current)
            while at < finish do
                local o = code[at]
                if COND[o.n] and not o.bool then
                    if o.A == reg and current then pending[reg] = current end
                    local p = jumpCond(o)
                    local x = walk(o.target, current)
                    local y = walk(o.nxt, current)
                    return choose(p, x, y)
                end
                capture = {reg = reg}
                execute(o, finish)
                if capture.value then current, last = finalize(capture.value), capture.at end
                capture = nil
                at = o.nxt
            end
            return current or atom("nil --[[velox_diagnostic: missing branch value]]")
        end
        local value = walk(pc, pending[reg])
        pending[reg] = nil
        if not last then return nil end
        flush()
        materialize(defAt[last.pc * 256 + reg], value)
        return finish
    end

    local function predeclare(s, e)
        for _, w in ipairs(webs) do
            if not w.declared and not w.inlined then
                local inside, outside = false, false
                for _, pc in ipairs(w.occ) do
                    if pc >= s and pc < e then inside = true else outside = true end
                end
                if inside and outside then
                    emit("local " .. nameOf(w))
                    w.declared = true
                end
            end
        end
    end

    local function farTarget(pc)
        local o = code[pc]
        return o and o.n == "JUMP" and o.target or nil
    end
    local function isExit(loop, t)
        return loop ~= nil and (t == loop.exit or t == loop.far)
    end

    local region
    local function block(s, e, loop)
        local saved = out
        out = {}
        region(s, e, loop)
        flush()
        local result = out
        out = saved
        return result
    end

    local function backLoop(h, j)
        local exit = code[j].nxt
        local loop = {head = h, cont = j, exit = exit, far = farTarget(exit)}
        local q = h
        while q < j and exprOnly(code[q]) do q = code[q].nxt end
        if q < j and code[q] and COND[code[q].n] and not code[q].bool then
            local jumps, n = chain(q, j)
            if isExit(loop, jumps[n].target) then
                local s = h
                while s < q do execute(code[s], q) s = code[s].nxt end
                local cond = evaluate(jumps, n)
                flush()
                predeclare(h, exit)
                emit({kind = "loop", head = "while " .. cond.s .. " do", body = block(jumps[n].nxt, j, loop)})
                return exit
            end
        end
        local c = prev[j]
        local continues = false
        for pc = h, j - 1 do
            if code[pc] and code[pc].target == j then continues = true end
        end
        if not continues and c and code[c] and COND[code[c].n] and code[c].target == exit then
            local jumps = {code[c]}
            local p = prev[c]
            while p and p >= h and code[p] do
                local o = code[p]
                if COND[o.n] and (o.target == j or o.target == exit) then table.insert(jumps, 1, o)
                elseif not exprOnly(o) then break end
                p = prev[p]
            end
            predeclare(h, exit)
            local saved = out
            out = {}
            loop.cont = jumps[1].pc
            region(h, jumps[1].pc, loop)
            local taken, s = {}, jumps[1].pc
            for i, jump in ipairs(jumps) do
                while s < jump.pc do execute(code[s], jump.pc) s = code[s].nxt end
                taken[i] = jumpCond(jump)
                s = jump.nxt
            end
            local cond = taken[#jumps]
            for i = #jumps - 1, 1, -1 do
                if jumps[i].target == exit then cond = logic("or", taken[i], cond)
                else cond = logic("and", negate(taken[i]), cond) end
            end
            local body = out
            out = saved
            emit({kind = "loop", head = "repeat", body = body, tail = "until " .. cond.s})
            return exit
        end
        predeclare(h, exit)
        emit({kind = "loop", head = "while true do", body = block(h, j, loop)})
        return exit
    end

    local function ifStatement(pc, stop, loop)
        local jumps, n = chain(pc, stop)
        local cond = evaluate(jumps, n)
        local T, F = jumps[n].nxt, jumps[n].target
        flush()
        if F > stop or F < T then
            local jump = code[stop]
            if isExit(loop, F) then
                emit({kind = "if", cond = negate(cond), yes = {"break"}})
                return T
            elseif loop and (F == loop.cont or F == loop.head) then
                emit({kind = "if", cond = negate(cond), yes = {"continue"}})
                return T
            elseif not (jump and jump.n == "JUMP" and jump.target == F) then
                emit("-- velox_diagnostic: branch leaves its block")
            end
            F = stop
        end
        local thenEnd, elseEnd = F, nil
        local lastPc = prev[F]
        local j = lastPc and lastPc >= T and code[lastPc]
        if j and (j.n == "JUMP" or j.n == "JUMPX") and j.target > F and not isExit(loop, j.target) then
            if j.target <= stop then thenEnd, elseEnd = lastPc, j.target
            elseif code[stop] and code[stop].n == "JUMP" and code[stop].target == j.target then
                thenEnd, elseEnd = lastPc, stop
            end
        end
        predeclare(pc, elseEnd or F)
        local node = {kind = "if", cond = cond, yes = block(T, thenEnd, loop)}
        if elseEnd then node.no = block(F, elseEnd, loop) end
        emit(node)
        return elseEnd or F
    end

    local function numericFor(o)
        local A, exit = o.A, o.target
        local latch = prev[exit]
        local limit = read(A, o.pc)
        local step = read(A + 1, o.pc)
        local start = read(A + 2, o.pc)
        flush()
        local w = defAt[o.pc * 256 + A + 2].web
        nameOf(w, "i")
        w.declared = true
        predeclare(o.pc, exit)
        local head = "for " .. w.name .. " = " .. start.s .. ", " .. limit.s
        if step.s ~= "1" then head = head .. ", " .. step.s end
        emit({kind = "loop", head = head .. " do",
            body = block(o.nxt, latch, {head = o.nxt, cont = latch, exit = exit, far = farTarget(exit)})})
        return exit
    end

    local function genericFor(o)
        local A, loopOp = o.A, code[o.target]
        local exit = loopOp.nxt
        local iterator
        if multi and multi.reg == A then
            iterator, multi = multi.s, nil
        else
            local parts = {read(A, o.pc).s, read(A + 1, o.pc).s, read(A + 2, o.pc).s}
            while #parts > 1 and parts[#parts] == "nil" do parts[#parts] = nil end
            iterator = table_concat(parts, ", ")
        end
        flush()
        local names = {}
        local count = bit_band(loopOp.aux, 0xFF)
        for i = 1, count do
            local d = defAt[o.pc * 256 + A + 2 + i]
            local hint = count == 2 and (i == 1 and "k" or "v") or nil
            names[i] = (d.count == 0 and d.web.ndefs == 1) and "_" or nameOf(d.web, hint)
            d.web.declared = true
        end
        predeclare(o.pc, exit)
        emit({kind = "loop", head = "for " .. table_concat(names, ", ") .. " in " .. iterator .. " do",
            body = block(o.nxt, o.target, {head = o.nxt, cont = o.target, exit = exit, far = farTarget(exit)})})
        return exit
    end

    region = function(pc, stop, loop)
        while pc < stop do
            local o = code[pc]
            if not o then break end
            local latches = loops[pc]
            local level = (entered[pc] or 0) + 1
            if latches and latches[level] and latches[level] < stop then
                entered[pc] = level
                local after = backLoop(pc, latches[level])
                entered[pc] = level - 1
                pc = after
            elseif COND[o.n] and not o.bool then
                pc = valueExpression(pc, stop) or ifStatement(pc, stop, loop)
            elseif o.n == "FORNPREP" then
                pc = numericFor(o)
            elseif o.n:sub(1, 8) == "FORGPREP" and code[o.target] then
                pc = genericFor(o)
            elseif o.n == "JUMP" or o.n == "JUMPX" or o.n == "JUMPBACK" then
                local t = o.target
                local word
                if isExit(loop, t) then word = "break"
                elseif loop and (t == loop.cont or t == loop.head) then word = "continue" end
                if word then
                    stmt(o.nxt < stop and ("do " .. word .. " end") or word)
                elseif t ~= o.nxt then
                    stmt("-- velox_diagnostic: unresolved jump")
                end
                pc = o.nxt
            else
                execute(o, stop)
                pc = o.nxt
            end
        end
    end

    region(0, proto.instructionCount, nil)
    flush()
    return out, params
end

local function globalNames(decoded)
    local used = {game = true, workspace = true, script = true, self = true}
    for _, proto in ipairs(decoded.protos) do
        for _, data in ipairs(proto.instructions) do
            local n = data.insn.name
            if n == "GETGLOBAL" or n == "SETGLOBAL" then
                used[constString(proto, data.aux)] = true
            elseif n == "GETIMPORT" then
                local first = importParts(proto, data.aux)[1]
                if first then used[first] = true end
            end
        end
    end
    return used
end

local function decompileProtoBody(proto, decoded, indent)
    local body = lift(proto, decoded, {}, globalNames(decoded))
    local lines = {}
    for _, p in ipairs(decoded.protos) do
        for _, warning in ipairs(p.parseWarnings or {}) do
            lines[#lines + 1] = "-- VELOX_DIAGNOSTIC: parser: " .. tostring(warning)
        end
    end
    render(body, indent or 0, lines)
    if #lines == 0 then return "-- (empty script)" end
    return table_concat(lines, "\n")
end

local function generateDisassemblyText(decoded)
    if not decoded or not decoded.protos then
        return "-- No disassembly available"
    end

    local lines = {}
    table.insert(lines, "-- Full Disassembly")
    table.insert(lines, "-- =================")
    table.insert(lines, string_format("-- Bytecode version: %d", decoded.version or 0))
    table.insert(lines, string_format("-- Encoding key: %d", decoded.encodingKey or 0))
    table.insert(lines, string_format("-- Proto count: %d", decoded.protoCount or 0))
    table.insert(lines, string_format("-- Entry point: proto %d", decoded.entryPoint or 0))
    table.insert(lines, "")

    for protoIdx, proto in ipairs(decoded.protos) do
        table.insert(lines, string_format("-- Proto %d: %s", protoIdx - 1, proto.name or "<anonymous>"))
        table.insert(lines, string_format("--   Parameters: %d%s", proto.parameterCount or 0, proto.isVararg and " (vararg)" or ""))
        table.insert(lines, string_format("--   Upvalues: %d", proto.upvalueCount or 0))
        table.insert(lines, string_format("--   Instructions: %d logical / %d code words", proto.logicalInstructionCount or #proto.instructions, proto.instructionCount or 0))
        for _, warning in ipairs(proto.parseWarnings or {}) do
            table.insert(lines, "--   Parser warning: " .. tostring(warning))
        end
        for _, warning in ipairs(proto.cfgWarnings or {}) do
            table.insert(lines, "--   CFG warning: " .. tostring(warning))
        end
        table.insert(lines, "")

        if proto.instructions then
            for insnIdx, insnData in ipairs(proto.instructions) do
                local insn = insnData.insn
                local aux = insnData.aux
                local pc = (insnData.wordPc and (insnData.wordPc - 1)) or (insnIdx - 1)
                local pseudo = formatPseudo(insn, aux, decoded.strings, proto.constants)
                local line = string_format("  [%4d] %s", pc, pseudo or "-- <no pseudo>")
                table.insert(lines, line)
            end
        end
        table.insert(lines, "")
    end

    return table_concat(lines, "\n")
end

local function decompileImpl(script, config)
    local bytecode, err = getBytecode(script)
    if not bytecode then
        return "-- Failed to dump bytecode: " .. tostring(err)
    end
    clearDebugComments()
    local decoded, decodeErr = disassemble(bytecode, config)
    if not decoded then
        return "-- Failed to disassemble bytecode: " .. tostring(decodeErr)
    end
    local entryProto = decoded.entryProto
    if not entryProto then
        return "-- No entry proto"
    end
    local body = decompileProtoBody(entryProto, decoded, 0)
    if not body or body == "" then
        return "-- No instructions or decompilation failed"
    end
    local debugComments = getDebugComments()
    local result = ""
    if debugComments ~= "" then
        result = debugComments .. "\n" .. body
    else
        result = body
    end

    if Config.debugMode then
        local disassemblyText = generateDisassemblyText(decoded)
        result = result .. "\n\n" .. disassemblyText
    end

    return result
end
local function decompiled(script, config)
	local ok, result = pcall(decompileImpl, script, config)
	if ok and type(result) == "string" then
		return result
	end
	if not ok then
		return "-- Decompiler crashed internally: " .. tostring(result)
	end
	return "-- Decompiler returned nil instead of string"
end
local function parseConstants(bytecode, pos, strings)
	addDebugCommentf("parseConstants: Starting at position %d", pos)
	local constants = {}
	local count, newPos = readVarInt(bytecode, pos)
	if not count then
		print("Failed to read constant count at", pos)
		addDebugComment("parseConstants: Failed to read constant count")
		return nil, pos
	end
	addDebugCommentf("parseConstants: Constant count = %d", count)
	pos = newPos
	for i = 1, count do
		local constType = readU8(bytecode, pos)
		if not constType then
			print("Failed to read constType for constant", i, "at", pos)
			addDebugCommentf("parseConstants: Failed to read constType for constant %d", i)
			return nil, pos
		end
		pos = pos + 1
		addDebugCommentf("parseConstants: Constant %d: type=%d", i, constType)
		if constType == 0 then
			constants[i] = Constant.new("nil", nil)
			addDebugCommentf("parseConstants: Constant %d = nil", i)
		elseif constType == 1 then
			local val = readU8(bytecode, pos)
			if not val then print("Failed to read boolean value at", pos); return nil, pos end
			pos = pos + 1
			constants[i] = Constant.new("boolean", val ~= 0)
			addDebugCommentf("parseConstants: Constant %d = boolean(%s)", i, tostring(val ~= 0))
		elseif constType == 2 then
			local value = readF64(bytecode, pos)
			if not value then print("Failed to read number bytes at", pos); return nil, pos end
			pos = pos + 8
			constants[i] = Constant.new("number", value)
			addDebugCommentf("parseConstants: Constant %d = number(%s)", i, tostring(value))
		elseif constType == 3 then
			local strIdx, newPos = readVarInt(bytecode, pos)
			if not strIdx then print("Failed to read string index at", pos); return nil, pos end
			pos = newPos
			constants[i] = Constant.new("string", strings[strIdx] or "")
			addDebugCommentf("parseConstants: Constant %d = string(%q) [idx=%d]", i, strings[strIdx] or "", strIdx)
		elseif constType == 4 then
			local importId = readU32(bytecode, pos)
			if not importId then print("Failed to read import ID at", pos); return nil, pos end
			pos = pos + 4
			local count = bit32.rshift(importId, 30)
			local parts = {}
			for j = 1, count do
				local shifted = bit32.band(bit32.rshift(importId, 30 - j * 10), 1023)
				local ref = constants[shifted + 1]
				parts[j] = ref and ref.value or ""
			end
			local importPath = table.concat(parts, ".")
			constants[i] = Constant.new("import", importPath)
			addDebugCommentf("parseConstants: Constant %d = import(%s)", i, importPath)
			if count >= 1 and parts[1] and type(parts[1]) == "string" then
				addBuiltin(parts[1])
			end
		elseif constType == 5 then
			local keyCount, newPos = readVarInt(bytecode, pos)
			if not keyCount then print("Failed to read table keyCount at", pos); return nil, pos end
			pos = newPos
			local keys = {}
			for k = 1, keyCount do
				local keyIdx, newPos = readVarInt(bytecode, pos)
				if not keyIdx then print("Failed to read table keyIdx at", pos); return nil, pos end
				pos = newPos
				keys[k] = constants[keyIdx + 1]
			end
			constants[i] = Constant.new("table", keys)
			addDebugCommentf("parseConstants: Constant %d = table with %d keys", i, keyCount)
		elseif constType == 6 then
			local closureIdx, newPos = readVarInt(bytecode, pos)
			if not closureIdx then print("Failed to read closure index at", pos); return nil, pos end
			pos = newPos
			constants[i] = Constant.new("closure", closureIdx)
			addDebugCommentf("parseConstants: Constant %d = closure(proto=%d)", i, closureIdx)
		elseif constType == 7 then
			local x = readF32(bytecode, pos)
			if not x then print("Failed to read vector x at", pos); return nil, pos end
			pos = pos + 4
			local y = readF32(bytecode, pos)
			if not y then print("Failed to read vector y at", pos); return nil, pos end
			pos = pos + 4
			local z = readF32(bytecode, pos)
			if not z then print("Failed to read vector z at", pos); return nil, pos end
			pos = pos + 4
			local w = readF32(bytecode, pos)
			if not w then print("Failed to read vector w at", pos); return nil, pos end
			pos = pos + 4
			constants[i] = Constant.new("vector", {x, y, z, w})
			addDebugCommentf("parseConstants: Constant %d = vector(%s, %s, %s, %s)", i, tostring(x), tostring(y), tostring(z), tostring(w))
		elseif constType == 8 then
			local keyCount, newPos = readVarInt(bytecode, pos)
			if not keyCount then print("Failed to read table+k keyCount at", pos); return nil, pos end
			pos = newPos
			local pairs_ = {}
			for k = 1, keyCount do
				local keyIdx, newPos = readVarInt(bytecode, pos)
				if not keyIdx then print("Failed to read table+k key at", pos); return nil, pos end
				pos = newPos
				local constantIdx = readI32(bytecode, pos)
				if not constantIdx then print("Failed to read table+k value at", pos); return nil, pos end
				pos = pos + 4
				pairs_[k] = {
					key = constants[keyIdx + 1],
					value = constantIdx >= 0 and constants[constantIdx + 1] or nil,
				}
			end
			constants[i] = Constant.new("table+k", pairs_)
			addDebugCommentf("parseConstants: Constant %d = table+k with %d pairs", i, keyCount)
		elseif constType == 9 then
			local isNegative = readU8(bytecode, pos)
			if not isNegative then print("Failed to read integer sign at", pos); return nil, pos end
			pos = pos + 1
			local magnitude, newPos = readVarInt64(bytecode, pos)
			if not magnitude then print("Failed to read integer magnitude at", pos); return nil, pos end
			pos = newPos
			local value = isNegative ~= 0 and -magnitude or magnitude
			constants[i] = Constant.new("integer", value)
			constants[i].isNegative = isNegative ~= 0
			addDebugCommentf("parseConstants: Constant %d = integer(%s)", i, tostring(value))
		elseif constType == 11 then
			local x = readF64(bytecode, pos)
			local y = readF64(bytecode, pos + 8)
			local z = readF64(bytecode, pos + 16)
			local w = readF64(bytecode, pos + 24)
			if x == nil or y == nil or z == nil or w == nil then
				return nil, pos
			end
			pos = pos + 32
			constants[i] = Constant.new("vector", {x, y, z, w})
			constants[i].doublePrecision = true
			addDebugCommentf("parseConstants: Constant %d = double vector(%s, %s, %s, %s)", i, tostring(x), tostring(y), tostring(z), tostring(w))
		elseif constType == 10 then
			local classNameIdx, newPos = readVarInt(bytecode, pos)
			if not classNameIdx then print("Failed to read class name idx at", pos); return nil, pos end
			pos = newPos
			local propCount, newPos = readVarInt(bytecode, pos)
			if not propCount then print("Failed to read class propCount at", pos); return nil, pos end
			pos = newPos
			local methodCount, newPos = readVarInt(bytecode, pos)
			if not methodCount then print("Failed to read class methodCount at", pos); return nil, pos end
			pos = newPos
			local properties = {}
			for k = 1, propCount do
				local memberIdx, newPos = readVarInt(bytecode, pos)
				if not memberIdx then print("Failed to read class property idx at", pos); return nil, pos end
				pos = newPos
				properties[k] = constants[memberIdx + 1]
			end
			local methods = {}
			for k = 1, methodCount do
				local memberIdx, newPos = readVarInt(bytecode, pos)
				if not memberIdx then print("Failed to read class method idx at", pos); return nil, pos end
				pos = newPos
				methods[k] = constants[memberIdx + 1]
			end
			local classConst = Constant.new("class", nil)
			classConst.className = constants[classNameIdx + 1]
			classConst.properties = properties
			classConst.methods = methods
			constants[i] = classConst
			addDebugCommentf("parseConstants: Constant %d = class(%s) with %d props, %d methods", i, tostring(constants[classNameIdx + 1] and constants[classNameIdx + 1]:getValue()), propCount, methodCount)
		else
			print("Unknown constant type", constType, "at position", pos)
			addDebugCommentf("parseConstants: Unknown constant type %d at position %d", constType, pos)
			constants[i] = Constant.new("unknown", constType)
		end
	end
	addDebugCommentf("parseConstants: Completed parsing %d constants, new position = %d", count, pos)
	return constants, pos
end
local function parseProto(bytecode, pos, strings, protoIndex, typesVersion, version, deserializer, encodingKey)
	addDebugCommentf("parseProto: Parsing proto %d at position %d", protoIndex, pos)
	local startPos = pos
	local protoSize, protoBodyStart, protoEnd
	if version >= 12 then
		protoSize, pos = readVarInt(bytecode, pos)
		if protoSize == nil or protoSize < 4 then
			return nil, pos
		end
		protoBodyStart = pos
		protoEnd = protoBodyStart + protoSize
		if protoEnd < protoBodyStart or protoEnd > #bytecode then
			return nil, pos
		end
	end
	local proto = Proto.new(protoIndex)
	proto.maxStackSize = readU8(bytecode, pos)
	if not proto.maxStackSize then print("Failed to read maxStackSize at", pos); return nil, pos end
	pos = pos + 1
	addDebugCommentf("parseProto: Proto %d - maxStackSize=%d", protoIndex, proto.maxStackSize)
	proto.parameterCount = readU8(bytecode, pos)
	if not proto.parameterCount then print("Failed to read parameterCount at", pos); return nil, pos end
	pos = pos + 1
	addDebugCommentf("parseProto: Proto %d - parameterCount=%d", protoIndex, proto.parameterCount)
	proto.upvalueCount = readU8(bytecode, pos)
	if not proto.upvalueCount then print("Failed to read upvalueCount at", pos); return nil, pos end
	pos = pos + 1
	addDebugCommentf("parseProto: Proto %d - upvalueCount=%d", protoIndex, proto.upvalueCount)
	proto.isVararg = readU8(bytecode, pos) == 1
	pos = pos + 1
	addDebugCommentf("parseProto: Proto %d - isVararg=%s", protoIndex, tostring(proto.isVararg))
	if version >= 4 then
		local flags = readU8(bytecode, pos)
		if not flags then print("Failed to read flags at", pos); return nil, pos end
		pos = pos + 1
		proto.typeFlags = flags
		addDebugCommentf("parseProto: Proto %d - typeFlags=0x%02X", protoIndex, flags)
		local typeSize, newPos = readVarInt(bytecode, pos)
		if not typeSize then print("Failed to read typeSize at", pos); return nil, pos end
		pos = newPos
		proto.typeSize = typeSize
		addDebugCommentf("parseProto: Proto %d - typeSize=%d", protoIndex, typeSize)
		if typeSize > 0 then
			pos = pos + typeSize
		end
	end
	local insnCount, newPos = readVarInt(bytecode, pos)
	if not insnCount then print("Failed to read insnCount at", pos); return nil, pos end
	pos = newPos
	if insnCount > math.floor((#bytecode - pos) / 4) then
		return nil, pos
	end
	proto.instructionCount = insnCount
	addDebugCommentf("parseProto: Proto %d - instructionCount=%d", protoIndex, insnCount)
	local wordsConsumed = 0
	local logicalIndex = 0
	while wordsConsumed < proto.instructionCount do
		local word = readU32(bytecode, pos)
		if not word then print("Failed to read instruction word at", pos); return nil, pos end
		local insn, meta, words = decodeInstruction(word, encodingKey)
		if not meta then
			local warning = string.format(
				"Unknown opcode %d at word PC %d (byte offset %d); remaining instruction words were not decoded.",
				insn.opcode,
				wordsConsumed,
				pos
			)
			table_insert(proto.parseWarnings, warning)
				print("[Velox Decompiler] " .. warning)
			addDebugCommentf("parseProto: Proto %d - %s", protoIndex, warning)
			pos = pos + (proto.instructionCount - wordsConsumed) * 4
			break
		end
		local auxWord = nil
		if meta.aux then
			auxWord = readU32(bytecode, pos + 4)
			if not auxWord then print("Failed to read aux word at", pos + 4); return nil, pos end
			addDebugCommentf("parseProto: Proto %d - Instruction %d has aux word 0x%08X", protoIndex, logicalIndex, auxWord)
		end
		insn.aux = auxWord
		insn.meta = meta
		insn.pc = wordsConsumed
		insn.logicalPc = logicalIndex
		table.insert(proto.instructions, {insn = insn, aux = auxWord, meta = meta, wordPc = wordsConsumed + 1})
		logicalIndex = logicalIndex + 1
		pos = pos + 4
		wordsConsumed = wordsConsumed + 1
		if words == 2 then
			pos = pos + 4
			wordsConsumed = wordsConsumed + 1
		end
	end
	proto.logicalInstructionCount = logicalIndex
	addDebugCommentf("parseProto: Proto %d - Parsed %d logical instructions", protoIndex, logicalIndex)
	local constants, newPos = parseConstants(bytecode, pos, strings)
	if not constants or not newPos then
		print("Failed to parse constants at", pos)
		return nil, pos
	end
	pos = newPos
	for _, const in ipairs(constants) do
		table.insert(proto.constants, const)
	end
	addDebugCommentf("parseProto: Proto %d - Parsed %d constants", protoIndex, #constants)
	local childCount, newPos = readVarInt(bytecode, pos)
	if not childCount then print("Failed to read childCount at", pos); return nil, pos end
	pos = newPos
	proto.childCount = childCount
	addDebugCommentf("parseProto: Proto %d - childCount=%d", protoIndex, childCount)
	for k = 1, proto.childCount do
		local childId, newPos = readVarInt(bytecode, pos)
		if not childId then print("Failed to read childId at", pos); return nil, pos end
		pos = newPos
		table.insert(proto.children, childId)
		addDebugCommentf("parseProto: Proto %d - Child %d: protoId=%d", protoIndex, k, childId)
	end
	local lineDefined, newPos = readVarInt(bytecode, pos)
	if not lineDefined then print("Failed to read lineDefined at", pos); return nil, pos end
	pos = newPos
	proto.lineDefined = lineDefined
	addDebugCommentf("parseProto: Proto %d - lineDefined=%d", protoIndex, lineDefined)
	proto.lastLineDefined = 0
	local nameIdx, newPos = readVarInt(bytecode, pos)
	if not nameIdx then print("Failed to read nameIdx at", pos); return nil, pos end
	pos = newPos
	proto.name = nameIdx ~= 0 and strings[nameIdx] or nil
	addDebugCommentf("parseProto: Proto %d - name=%s", protoIndex, tostring(proto.name))
	local hasLineInfo = readU8(bytecode, pos)
	if not hasLineInfo then print("Failed to read hasLineInfo at", pos); return nil, pos end
	pos = pos + 1
	proto.hasLineInfo = hasLineInfo == 1
	addDebugCommentf("parseProto: Proto %d - hasLineInfo=%s", protoIndex, tostring(proto.hasLineInfo))
	if proto.hasLineInfo then
		local lineGapLog2 = readU8(bytecode, pos)
		if not lineGapLog2 then return nil, pos end
		pos = pos + 1
		local lineInfo = {}
		for pc = 1, insnCount do
			local delta = readU8(bytecode, pos)
			if not delta then return nil, pos end
			pos = pos + 1
			local last = pc > 1 and lineInfo[pc - 1] or 0
			lineInfo[pc] = bit_band(last + delta, 0xFF)
		end
		addDebugCommentf("parseProto: Proto %d - Parsed line info for %d instructions", protoIndex, insnCount)
		local intervals = bit_rshift(insnCount - 1, lineGapLog2) + 1
		local absLineInfo = {}
		local lastLine = 0
		for k = 1, intervals do
			local delta = readI32(bytecode, pos)
			if not delta then return nil, pos end
			pos = pos + 4
			lastLine = lastLine + delta
			absLineInfo[k] = lastLine
		end
		addDebugCommentf("parseProto: Proto %d - Parsed %d line intervals", protoIndex, intervals)
		local lineDefinedArr = {}
		for wordPc = 1, insnCount do
			lineDefinedArr[wordPc] = absLineInfo[bit_rshift(wordPc - 1, lineGapLog2) + 1] + lineInfo[wordPc]
		end
		proto.lineDefinedByWordPc = lineDefinedArr
		for _, insnEntry in ipairs(proto.instructions) do
			insnEntry.line = lineDefinedArr[insnEntry.wordPc]
		end
		if insnCount > 0 then
			proto.lastLineDefined = lineDefinedArr[insnCount]
			addDebugCommentf("parseProto: Proto %d - lastLineDefined=%d", protoIndex, proto.lastLineDefined)
		end
	end
	local hasDebugInfo = readU8(bytecode, pos)
	if not hasDebugInfo then print("Failed to read hasDebugInfo at", pos); return nil, pos end
	pos = pos + 1
	proto.hasDebugInfo = hasDebugInfo == 1
	addDebugCommentf("parseProto: Proto %d - hasDebugInfo=%s", protoIndex, tostring(proto.hasDebugInfo))
	if proto.hasDebugInfo then
		local localCount, newPos = readVarInt(bytecode, pos)
		if not localCount then return nil, pos end
		pos = newPos
		addDebugCommentf("parseProto: Proto %d - localCount=%d", protoIndex, localCount)
		for k = 1, localCount do
			local nameIdx, newPos = readVarInt(bytecode, pos)
			if not nameIdx then return nil, pos end
			pos = newPos
			local startPc, newPos = readVarInt(bytecode, pos)
			if not startPc then return nil, pos end
			pos = newPos
			local endPc, newPos = readVarInt(bytecode, pos)
			if not endPc then return nil, pos end
			pos = newPos
			local reg = readU8(bytecode, pos)
			if not reg then return nil, pos end
			pos = pos + 1
			local localName = nameIdx ~= 0 and strings[nameIdx] or nil
			local localObj = Local.new(reg, localName, startPc, endPc)
			table.insert(proto.locals, localObj)
			addDebugCommentf("parseProto: Proto %d - Local %d: name=%s, reg=%d, pc=%d-%d", protoIndex, k, tostring(localName), reg, startPc, endPc)
		end
		local upvalueCount, newPos = readVarInt(bytecode, pos)
		if not upvalueCount then return nil, pos end
		pos = newPos
		addDebugCommentf("parseProto: Proto %d - upvalueCount=%d", protoIndex, upvalueCount)
		for k = 1, upvalueCount do
			local nameIdx, newPos = readVarInt(bytecode, pos)
			if not nameIdx then return nil, pos end
			pos = newPos
			local upvalName = nameIdx ~= 0 and strings[nameIdx] or nil
			local upvalObj = Upvalue.new(k - 1, upvalName)
			table.insert(proto.upvalues, upvalObj)
			addDebugCommentf("parseProto: Proto %d - Upvalue %d: name=%s", protoIndex, k, tostring(upvalName))
		end
	end
	if version >= 11 then
		local feedbackCount, newPos = readVarInt(bytecode, pos)
		if not feedbackCount then return nil, pos end
		pos = newPos
		proto.feedbackCount = feedbackCount
		addDebugCommentf("parseProto: Proto %d - feedbackCount=%d", protoIndex, feedbackCount)
		proto.feedback = {}
		for _ = 1, proto.feedbackCount do
			local slotType = readU8(bytecode, pos)
			if not slotType then return nil, pos end
			pos = pos + 1
			local slotPc, newPos = readVarInt(bytecode, pos)
			if not slotPc then return nil, pos end
			pos = newPos
			table.insert(proto.feedback, {type = slotType, pc = slotPc})
			addDebugCommentf("parseProto: Proto %d - Feedback: type=%d, pc=%d", protoIndex, slotType, slotPc)
		end
	end
	if version >= 12 then
		if pos > protoEnd then
			addDebugCommentf("parseProto: Proto %d overran declared size by %d bytes", protoIndex, pos - protoEnd)
			return nil, pos
		end
		if pos < protoEnd then
			local skippedBytes = protoEnd - pos
			local warning = string.format(
				"Skipped %d unparsed trailing bytes inside the declared prototype body.",
				skippedBytes
			)
			table_insert(proto.parseWarnings, warning)
			addDebugCommentf("parseProto: Proto %d - %s", protoIndex, warning)
		end
		pos = protoEnd
	end
	addDebugCommentf("parseProto: Proto %d - Completed parsing, bytes consumed: %d", protoIndex, pos - startPos)
	return proto, pos
end
disassemble = function(bytecode, config)
	addDebugComment("disassemble: Starting disassembly")
	addDebugCommentf("disassemble: Bytecode length = %d bytes", #bytecode)
	local cfgParam = config or Config
	addDebugCommentf("disassemble: Debug mode = %s", tostring(cfgParam.debugMode))
	local encodingKey, keyErr = determineEncodingKey(bytecode, cfgParam)
	if not encodingKey then
		addDebugComment("disassemble: Failed to determine encoding key")
		return nil, keyErr or "failed to determine encoding key"
	end
	addDebugCommentf("disassemble: Encoding key = %d", encodingKey)
	local pos = 0
	local version = readU8(bytecode, pos)
	if not version then
		addDebugComment("disassemble: Failed to read bytecode version")
		return nil, "failed to read bytecode version"
	end
	pos = pos + 1
	addDebugCommentf("disassemble: Bytecode version = %d", version)
	if version == 0 then
		local len, newPos = readVarInt(bytecode, pos)
		local errorMsg = len and bytecode:sub(newPos + 1, newPos + len) or "compiler returned an error chunk"
		addDebugCommentf("disassemble: Compiler error: %s", errorMsg)
		return nil, errorMsg
	end
	local minVer = (cfgParam and cfgParam.supportedVersions and cfgParam.supportedVersions.min) or Config.supportedVersions.min or 3
	local maxVer = (cfgParam and cfgParam.supportedVersions and cfgParam.supportedVersions.max) or Config.supportedVersions.max or 14
	if version < minVer or version > maxVer then
		addDebugCommentf("disassemble: Unsupported version %d (supported: %d-%d)", version, minVer, maxVer)
		return nil, "unsupported bytecode version: " .. tostring(version)
	end
	local typesVersion = 0
	if version >= 4 then
		typesVersion = readU8(bytecode, pos)
		if not typesVersion then
			addDebugComment("disassemble: Failed to read types version")
			return nil, "failed to read types version"
		end
		pos = pos + 1
		addDebugCommentf("disassemble: Types version = %d", typesVersion)
	end
	local stringCount, newPos = readVarInt(bytecode, pos)
	if not stringCount then
		addDebugComment("disassemble: Failed to read string count")
		return nil, "failed to read string count"
	end
	pos = newPos
	if stringCount > #bytecode then
		return nil, "invalid string count exceeds bytecode size"
	end
	addDebugCommentf("disassemble: String count = %d", stringCount)
	local strings = {}
	for i = 1, stringCount do
		local len, newPos = readVarInt(bytecode, pos)
		if not len then break end
		pos = newPos
		strings[i] = bytecode:sub(pos + 1, pos + len)
		pos = pos + len
	end
	local userdataTypeNames = {}
	if typesVersion == 3 then
		addDebugComment("disassemble: Reading userdata type names")
		local idx = readU8(bytecode, pos)
		if not idx then
			addDebugComment("disassemble: Failed to read userdata type name index")
			return nil, "failed to read userdata type name index"
		end
		pos = pos + 1
		while idx ~= 0 do
			local strIdx, newPos = readVarInt(bytecode, pos)
			if not strIdx then
				addDebugComment("disassemble: Failed to read userdata type name string ref")
				return nil, "failed to read userdata type name string ref"
			end
			pos = newPos
			if strIdx ~= 0 then
				userdataTypeNames[idx] = strings[strIdx] or ""
				addDebugCommentf("disassemble: UserdataType[%d] = %s", idx, userdataTypeNames[idx])
			end
			idx = readU8(bytecode, pos)
			if not idx then
				addDebugComment("disassemble: Failed to read userdata type name index")
				return nil, "failed to read userdata type name index"
			end
			pos = pos + 1
		end
	end
	local protoCount, newPos = readVarInt(bytecode, pos)
	if not protoCount then
		addDebugComment("disassemble: Failed to read proto count")
		return nil, "failed to read proto count"
	end
	pos = newPos
	if protoCount > math.floor((#bytecode - pos) / 4) then
		return nil, "invalid proto count exceeds remaining bytecode capacity"
	end
	addDebugCommentf("disassemble: Proto count = %d", protoCount)
	local deserializer = {
		strings = strings,
		isTyped = typesVersion > 0
	}
	local protos = {}
	for i = 1, protoCount do
		addDebugCommentf("disassemble: Parsing proto %d/%d", i, protoCount)
		local proto, newPos = parseProto(bytecode, pos, strings, i - 1, typesVersion, version, deserializer, encodingKey)
		if not proto then
			addDebugCommentf("disassemble: Failed to parse proto %d at position %d", i - 1, pos)
			return nil, "failed to parse proto " .. tostring(i - 1) .. " at position " .. tostring(pos)
		end
		protos[i] = proto
		pos = newPos
	end
	local entryPoint, newPos = readVarInt(bytecode, pos)
	if not entryPoint then
		addDebugComment("disassemble: Failed to read entry proto")
		return nil, "failed to read entry proto"
	end
	pos = newPos
	addDebugCommentf("disassemble: Entry point = proto %d", entryPoint)
	local entryProto = protos[(entryPoint or 0) + 1]
	addDebugCommentf("disassemble: Disassembly complete, total bytes processed: %d", pos)
	return {
		bytecode = bytecode,
		encodingKey = encodingKey,
		version = version,
		typesVersion = typesVersion,
		strings = strings,
		userdataTypeNames = userdataTypeNames,
		protoCount = protoCount,
		protos = protos,
		entryPoint = entryPoint,
		entryProto = entryProto,
		position = pos,
		config = cfgParam,
	}
end
local VeloxEnvironment = (type(getgenv) == "function" and getgenv()) or _G
VeloxEnvironment.decompile = decompiled
VeloxEnvironment.disassemble = disassemble

local DecompilerEnvironment = (type(getgenv) == "function" and getgenv()) or _G
local DecompilerPlayers = game:GetService("Players")
local DecompilerLocalPlayer = DecompilerPlayers.LocalPlayer

local DecompilerSettings = {
    outputFile = "Decompiled_Scripts_V18.txt",
    yieldEvery = 3,
    inventoryYieldEvery = 400,
    autoStart = true,
}

local DecompilerState = {
    running = false,
    stopRequested = false,
    phase = "Ready",
    current = 0,
    total = 0,
    instances = 0,
    localScripts = 0,
    moduleScripts = 0,
    exported = 0,
    partials = 0,
    duplicates = 0,
    failures = 0,
    activity = "Ready to scan client-visible scripts.",
}

local DecompilerUI = {}

local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

local THEME = {
    ink = Color3.fromRGB(20, 26, 46),
    surface = Color3.fromRGB(31, 39, 66),
    line = Color3.fromRGB(58, 70, 110),
    text = Color3.fromRGB(237, 240, 250),
    muted = Color3.fromRGB(152, 162, 196),
    accent = Color3.fromRGB(255, 180, 84),
    good = Color3.fromRGB(95, 208, 165),
    bad = Color3.fromRGB(255, 122, 133),
}
local WIDTH, HEIGHT, BUBBLE, CELLS = 360, 392, 62, 32

local function reducedMotion()
    local ok, value = pcall(function() return GuiService.ReducedMotionEnabled end)
    return ok and value == true
end
local function tween(object, duration, goal, style)
    local info = TweenInfo.new(reducedMotion() and 0 or duration, style or Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
    TweenService:Create(object, info, goal):Play()
end
local function uiCreate(className, parent, properties)
    local object = Instance.new(className)
    for property, value in pairs(properties or {}) do
        pcall(function() object[property] = value end)
    end
    object.Parent = parent
    return object
end
local function corner(parent, radius)
    uiCreate("UICorner", parent, {CornerRadius = UDim.new(0, radius)})
end
local function frame(parent, x, y, w, h, color, radius)
    local object = uiCreate("Frame", parent, {
        Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
        BackgroundColor3 = color, BorderSizePixel = 0,
    })
    if radius then corner(object, radius) end
    return object
end
local function label(parent, text, size, color, x, y, w, h, font, align)
    return uiCreate("TextLabel", parent, {
        BackgroundTransparency = 1, Text = text, TextSize = size, TextColor3 = color,
        Font = font or Enum.Font.GothamMedium, TextTruncate = Enum.TextTruncate.AtEnd,
        TextXAlignment = align or Enum.TextXAlignment.Left,
        Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
    })
end
local function button(parent, text, x, y, w, h, color, textColor, onTap)
    local object = uiCreate("TextButton", parent, {
        Text = text, TextSize = 15, TextColor3 = textColor, Font = Enum.Font.GothamBold,
        BackgroundColor3 = color, BorderSizePixel = 0, AutoButtonColor = false,
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromOffset(x + w / 2, y + h / 2), Size = UDim2.fromOffset(w, h),
    })
    corner(object, 10)
    local zoom = uiCreate("UIScale", object, {Scale = 1})
    object.MouseEnter:Connect(function() tween(zoom, 0.15, {Scale = 1.03}) end)
    object.MouseLeave:Connect(function() tween(zoom, 0.15, {Scale = 1}) end)
    object.MouseButton1Down:Connect(function() tween(zoom, 0.08, {Scale = 0.95}) end)
    object.MouseButton1Up:Connect(function() tween(zoom, 0.2, {Scale = 1}, Enum.EasingStyle.Back) end)
    object.Activated:Connect(onTap)
    return object
end

local function getGuiParent()
    if type(gethui) == "function" then
        local ok, parent = pcall(gethui)
        if ok and parent then return parent end
    end
    if DecompilerLocalPlayer then
        return DecompilerLocalPlayer:WaitForChild("PlayerGui")
    end
    error("No GUI parent is available.")
end

local updateDecompilerGui

local function buildDecompilerGui()
    if DecompilerUI.gui and DecompilerUI.gui.Parent then return true end

    local parent = getGuiParent()
    local old = parent:FindFirstChild("VeloxAutoDecompilerUI")
    if old then old:Destroy() end

    local gui = uiCreate("ScreenGui", parent, {
        Name = "VeloxAutoDecompilerUI", ResetOnSpawn = false, DisplayOrder = 9999,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    })
    local connections = {}
    local fit, open, placed = 1, true, false

    local panel = frame(gui, 0, 0, WIDTH, HEIGHT, THEME.ink, 16)
    panel.AnchorPoint, panel.Active = Vector2.new(0.5, 0.5), true
    uiCreate("UIStroke", panel, {Color = THEME.line, Thickness = 1.5})
    local zoom = uiCreate("UIScale", panel, {Scale = 1})

    local bubble = uiCreate("TextButton", gui, {
        Text = "V", TextSize = 16, Font = Enum.Font.GothamBold, TextColor3 = THEME.text,
        BackgroundColor3 = THEME.ink, AutoButtonColor = false, Visible = false,
        AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(BUBBLE, BUBBLE),
    })
    corner(bubble, BUBBLE / 2)
    uiCreate("UIStroke", bubble, {Color = THEME.accent, Thickness = 2.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border})
    local bubbleZoom = uiCreate("UIScale", bubble, {Scale = 1})

    local function place(target, x, y)
        local view = gui.AbsoluteSize
        local halfW = (target == panel and WIDTH * fit or BUBBLE) / 2
        local halfH = (target == panel and HEIGHT * fit or BUBBLE) / 2
        target.Position = UDim2.fromOffset(
            math.clamp(x, halfW, math.max(halfW, view.X - halfW)),
            math.clamp(y, halfH, math.max(halfH, view.Y - halfH)))
    end
    -- shrink to fit small or rotated screens
    local function resize()
        local view = gui.AbsoluteSize
        if view.X < 2 then return end
        fit = math.min(1, (view.X - 16) / WIDTH, (view.Y - 16) / HEIGHT)
        if open then zoom.Scale = fit end
        if not placed then
            placed = true
            place(panel, view.X / 2, view.Y / 2)
            place(bubble, BUBBLE, view.Y / 3)
        else
            place(panel, panel.Position.X.Offset, panel.Position.Y.Offset)
            place(bubble, bubble.Position.X.Offset, bubble.Position.Y.Offset)
        end
    end

    local function setOpen(value)
        open = value
        if open then
            bubble.Visible, panel.Visible = false, true
            zoom.Scale = fit * 0.82
            tween(zoom, 0.38, {Scale = fit}, Enum.EasingStyle.Back)
            place(panel, panel.Position.X.Offset, panel.Position.Y.Offset)
        else
            tween(zoom, 0.18, {Scale = fit * 0.6})
            task.delay(reducedMotion() and 0 or 0.18, function()
                if open then return end
                panel.Visible, bubble.Visible = false, true
                bubbleZoom.Scale = 0.3
                tween(bubbleZoom, 0.35, {Scale = 1}, Enum.EasingStyle.Back)
            end)
        end
    end

    -- drag with mouse or a single finger; a press without movement is a tap
    local function draggable(handle, target, onTap)
        local active, origin, start, moved
        handle.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1
                or input.UserInputType == Enum.UserInputType.Touch then
                active, origin, start, moved = input, input.Position, target.Position, false
            end
        end)
        table.insert(connections, UserInputService.InputChanged:Connect(function(input)
            if not active then return end
            local mouse = active.UserInputType == Enum.UserInputType.MouseButton1
                and input.UserInputType == Enum.UserInputType.MouseMovement
            if input == active or mouse then
                local delta = input.Position - origin
                if delta.Magnitude > 8 then moved = true end
                if moved then place(target, start.X.Offset + delta.X, start.Y.Offset + delta.Y) end
            end
        end))
        table.insert(connections, UserInputService.InputEnded:Connect(function(input)
            if active and (input == active or input.UserInputType == Enum.UserInputType.MouseButton1) then
                active = nil
                if not moved and onTap then onTap() end
            end
        end))
    end

    local header = frame(panel, 0, 0, WIDTH, 56, THEME.ink)
    header.BackgroundTransparency, header.Active = 1, true
    label(header, "Velox", 22, THEME.text, 16, 10, 70, 26, Enum.Font.GothamBold)
    label(header, "Decompiler V18", 12, THEME.muted, 16, 35, 140, 16)
    local pill = frame(header, 190, 16, 106, 26, THEME.surface, 13)
    local status = label(pill, "Ready", 12, THEME.good, 0, 0, 106, 26, Enum.Font.GothamBold, Enum.TextXAlignment.Center)
    button(header, "–", 306, 11, 40, 36, THEME.surface, THEME.text, function() setOpen(false) end)
    draggable(header, panel)
    draggable(bubble, bubble, function() setOpen(true) end)

    local count = label(panel, "0 / 0", 30, THEME.text, 16, 60, 190, 36, Enum.Font.GothamBold)
    local phase = label(panel, "Idle", 13, THEME.muted, 206, 68, 138, 24, nil, Enum.TextXAlignment.Right)

    -- progress: one cell lights up per slice of the scripts processed
    local strip = frame(panel, 16, 104, 328, 14, THEME.ink)
    strip.BackgroundTransparency = 1
    local cells, lit = {}, {}
    for i = 1, CELLS do
        cells[i] = frame(strip, (i - 1) * 10.3, 0, 8, 14, THEME.surface, 3)
    end

    local stats = {}
    for i, item in ipairs({
        {"exported", "Clean", THEME.good}, {"partials", "Partial", THEME.accent},
        {"duplicates", "Duplicate", THEME.muted}, {"failures", "Failed", THEME.bad},
    }) do
        local card = frame(panel, 16 + (i - 1) * 84, 130, 76, 52, THEME.surface, 10)
        local value = label(card, "0", 20, item[3], 0, 5, 76, 25, Enum.Font.GothamBold, Enum.TextXAlignment.Center)
        label(card, item[2], 11, THEME.muted, 0, 30, 76, 16, nil, Enum.TextXAlignment.Center)
        stats[item[1]] = {value = value, zoom = uiCreate("UIScale", value, {Scale = 1})}
    end

    local log = uiCreate("ScrollingFrame", panel, {
        Position = UDim2.fromOffset(16, 192), Size = UDim2.fromOffset(328, 128),
        BackgroundColor3 = THEME.surface, BorderSizePixel = 0, ScrollBarThickness = 4,
        ScrollBarImageColor3 = THEME.line, CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y,
    })
    corner(log, 10)
    uiCreate("UIListLayout", log, {SortOrder = Enum.SortOrder.LayoutOrder})
    uiCreate("UIPadding", log, {PaddingLeft = UDim.new(0, 10), PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6)})
    local lines, lineNumber, lastLine = {}, 0, nil
    local function addLine(text)
        if text == lastLine then return end
        lastLine, lineNumber = text, lineNumber + 1
        local line = label(log, text, 12, THEME.text, 0, 0, 310, 19, Enum.Font.Code)
        line.LayoutOrder, line.TextTransparency = lineNumber, 1
        tween(line, 0.3, {TextTransparency = 0})
        lines[#lines + 1] = line
        if #lines > 40 then table.remove(lines, 1):Destroy() end
        task.defer(function() log.CanvasPosition = Vector2.new(0, 100000) end)
    end

    button(panel, "Start scan", 16, 332, 220, 46, THEME.accent, THEME.ink, function()
        if type(DecompilerEnvironment.startAutoDecompile) == "function" then
            task.spawn(DecompilerEnvironment.startAutoDecompile)
        end
    end)
    button(panel, "Stop", 244, 332, 100, 46, THEME.surface, THEME.bad, function()
        if DecompilerState.running then
            DecompilerState.stopRequested = true
            updateDecompilerGui(nil, nil, nil, "Stopping after this script, then saving.", "STOPPING")
        end
    end)

    local function refresh(label_, message, ratio)
        local colors = {ERROR = THEME.bad, CANCELLED = THEME.accent, STOPPING = THEME.accent, SCANNING = THEME.accent}
        local words = {ERROR = "Error", CANCELLED = "Stopped", STOPPING = "Stopping", SCANNING = "Scanning", COMPLETE = "Done", READY = "Ready"}
        status.Text = words[label_] or label_
        tween(status, 0.25, {TextColor3 = colors[label_] or THEME.good})
        count.Text = string.format("%d / %d", DecompilerState.current, DecompilerState.total)
        phase.Text = DecompilerState.phase
        bubble.Text = DecompilerState.total > 0 and (math.floor(ratio * 100) .. "%") or "V"
        local filled = math.floor(ratio * CELLS + 0.0001)
        for i = 1, CELLS do
            local on = i <= filled
            if lit[i] ~= on then
                lit[i] = on
                tween(cells[i], 0.3, {BackgroundColor3 = on and THEME.accent or THEME.surface})
            end
        end
        for key, stat in pairs(stats) do
            local text = tostring(DecompilerState[key])
            if stat.value.Text ~= text then
                stat.value.Text = text
                stat.zoom.Scale = 1.3
                tween(stat.zoom, 0.3, {Scale = 1}, Enum.EasingStyle.Back)
            end
        end
        addLine((message:match("^[^\n]*")))
    end

    table.insert(connections, UserInputService.InputBegan:Connect(function(input, processed)
        if not processed and input.KeyCode == Enum.KeyCode.RightShift then setOpen(not open) end
    end))
    table.insert(connections, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize))
    gui.Destroying:Connect(function()
        for _, connection in ipairs(connections) do connection:Disconnect() end
    end)

    DecompilerUI.gui, DecompilerUI.refresh = gui, refresh

    -- pulse the next cell while a scan is running
    task.spawn(function()
        while gui.Parent do
            local index
            for i = 1, CELLS do
                if not lit[i] then index = i break end
            end
            if index and DecompilerState.running and panel.Visible and not reducedMotion() then
                tween(cells[index], 0.4, {BackgroundColor3 = THEME.line})
                task.wait(0.4)
                if not lit[index] then tween(cells[index], 0.4, {BackgroundColor3 = THEME.surface}) end
            end
            task.wait(0.4)
        end
    end)

    task.defer(function()
        resize()
        setOpen(true)
    end)
    return true
end

updateDecompilerGui = function(phase, current, total, message, state)
    DecompilerState.phase = phase or DecompilerState.phase
    DecompilerState.current = current or DecompilerState.current
    DecompilerState.total = total or DecompilerState.total
    DecompilerState.activity = tostring(message or DecompilerState.activity)

    local ratio = 0
    if DecompilerState.total > 0 then
        ratio = math.clamp(DecompilerState.current / DecompilerState.total, 0, 1)
    elseif state == "COMPLETE" then
        ratio = 1
    end

    pcall(function()
        if DecompilerUI.gui and DecompilerUI.gui.Parent then
            DecompilerUI.refresh(state or (DecompilerState.running and "SCANNING" or "READY"),
                DecompilerState.activity, ratio)
        end
    end)
end

local function getSafePath(instance)
    local ok, path = pcall(function()
        return instance:GetFullName()
    end)
    if ok and type(path) == "string" and path ~= "" then
        return path
    end

    local name = "Unknown"
    pcall(function()
        name = instance.Name
    end)
    return name
end

local function isAllowedGameInstance(instance)
    local root = instance
    while root and root.Parent and root.Parent ~= game do
        root = root.Parent
    end

    if not root then
        return false
    end

    local excludedRoots = {
        CoreGui = true,
        CorePackages = true,
        RobloxReplicatedStorage = true,
        PluginGuiService = true,
        [ "RobloxGui" ] = true,
    }

    if excludedRoots[root.Name] then
        return false
    end

    if root == DecompilerPlayers then
        local playerRoot = instance
        while playerRoot and playerRoot.Parent and playerRoot.Parent ~= DecompilerPlayers do
            playerRoot = playerRoot.Parent
        end
        return playerRoot == DecompilerLocalPlayer
    end

    return true
end

local function getRawBytecode(instance)
    local getters = {}
    if type(dumpstring) == "function" then
        getters[#getters + 1] = dumpstring
    end
    if type(getscriptbytecode) == "function" then
        getters[#getters + 1] = getscriptbytecode
    end

    for _, getter in ipairs(getters) do
        local ok, result = pcall(getter, instance)
        if ok and type(result) == "string" and #result > 0 then
            local lowered = string.lower(result)
            local isError = lowered:find("unable to decompress bytecode", 1, true)
                or lowered:find("failed to decompress bytecode", 1, true)
                or lowered:find("hash mismatch", 1, true)
                or lowered:find("zstd decompression", 1, true)
            if not isError then
                return result
            end
        end
    end

    return nil
end

local function assessDecompiledSource(source)
	if type(source) ~= "string" then
		return "FAILED", "Decompiler returned a non-string result."
	end

	local trimmed = source:match("^%s*(.-)%s*$") or source
	local lowered = string.lower(trimmed)
	if trimmed == "" then
		return "FAILED", "Decompiler returned empty source."
	end

	local failurePrefixes = {
		"-- failed to dump bytecode:",
		"-- failed to disassemble bytecode:",
		"-- decompiler crashed internally:",
		"-- decompiler returned nil instead of string",
		"-- no entry proto",
		"-- no instructions or decompilation failed",
	}
	for _, prefix in ipairs(failurePrefixes) do
		if string.sub(lowered, 1, #prefix) == prefix then
			return "FAILED", trimmed
		end
	end

	local issues = {}
	local knownMarkers = {
		"velox_diagnostic:",
		"velox_unsupported_opcode:",
		"velox_missing_child_proto:",
	}
	for _, marker in ipairs(knownMarkers) do
		if lowered:find(marker, 1, true) then
			table_insert(issues, "Reconstruction marker detected: " .. marker)
		end
	end

	local syntaxChecked = false
	if type(loadstring) == "function" then
		local ok, chunk, compileError = pcall(loadstring, trimmed)
		if not ok then
			table_insert(issues, "Luau syntax checker raised an error: " .. tostring(chunk))
		elseif type(chunk) ~= "function" then
			table_insert(issues, "Luau syntax validation failed: " .. tostring(compileError or "unknown compiler error"))
		else
			syntaxChecked = true
		end
	else
		table_insert(issues, "Luau syntax validation unavailable in this executor.")
	end

	if #issues > 0 then
		return "PARTIAL", table_concat(issues, "\n")
	end
	if not syntaxChecked then
		return "PARTIAL", "Source was not syntax-validated."
	end
	return "SUCCESS", "Luau syntax validation passed; semantic equivalence is not guaranteed."
end

local function buildDisassemblyDiagnostic(rawBytecode)
	if type(rawBytecode) ~= "string" or type(disassemble) ~= "function" then
		return "Disassembly unavailable: bytecode or disassembler is unavailable."
	end

	local ok, decoded, decodeError = pcall(disassemble, rawBytecode)
	if not ok then
		return "Disassembly diagnostic failed: " .. tostring(decoded)
	end
	if not decoded then
		return "Disassembly diagnostic failed: " .. tostring(decodeError or "unknown parser error")
	end
	return generateDisassemblyText(decoded)
end
local function resetDecompilerStats()
    DecompilerState.instances = 0
    DecompilerState.localScripts = 0
    DecompilerState.moduleScripts = 0
    DecompilerState.exported = 0
    DecompilerState.partials = 0
    DecompilerState.duplicates = 0
    DecompilerState.failures = 0
    DecompilerState.current = 0
    DecompilerState.total = 0
end

local function startAutoDecompile()
    if DecompilerState.running then
        return false, "A decompilation scan is already running."
    end

    buildDecompilerGui()

    local decompileFunction = DecompilerEnvironment.decompile
    if type(decompileFunction) ~= "function" then
        updateDecompilerGui(
            "Unavailable", 0, 0,
            "Decompiler core is unavailable. Reload the complete file.",
            "ERROR"
        )
        return false, "Decompiler core is unavailable."
    end

    if type(writefile) ~= "function" then
        updateDecompilerGui(
            "Unavailable", 0, 0,
            "This executor does not provide writefile().",
            "ERROR"
        )
        return false, "writefile() is unavailable."
    end

    DecompilerState.running = true
    DecompilerState.stopRequested = false
    resetDecompilerStats()

    task.spawn(function()
        local startedAt = os.clock()
        local targets = {}
        local output = {}
        local partialOutput = {}
        local failures = {}
        local disassemblyDiagnostics = {}
        local successfulBytecode = {}
        local partialBytecode = {}
        local failedBytecode = {}

        local okDescendants, descendants = pcall(function()
            return game:GetDescendants()
        end)

        if not okDescendants or type(descendants) ~= "table" then
            DecompilerState.running = false
            updateDecompilerGui(
                "Inventory failed", 0, 0,
                "Could not enumerate client-visible descendants.",
                "ERROR"
            )
            return
        end

        DecompilerState.instances = #descendants
        updateDecompilerGui(
            "Discovering", 0, #descendants,
            "Finding LocalScripts and ModuleScripts in client-visible game containers.",
            "SCANNING"
        )

        for index, instance in ipairs(descendants) do
            if DecompilerState.stopRequested then
                break
            end

            local okTarget, kind = pcall(function()
                if instance:IsA("LocalScript") then
                    return "LocalScript"
                elseif instance:IsA("ModuleScript") then
                    return "ModuleScript"
                end
                return nil
            end)

            if okTarget and kind and isAllowedGameInstance(instance) then
                targets[#targets + 1] = {
                    instance = instance,
                    path = getSafePath(instance),
                    kind = kind,
                }
                if kind == "LocalScript" then
                    DecompilerState.localScripts += 1
                else
                    DecompilerState.moduleScripts += 1
                end
            end

            if index % DecompilerSettings.inventoryYieldEvery == 0
                or index == #descendants then
                updateDecompilerGui(
                    "Discovering",
                    index,
                    #descendants,
                    string.format(
                        "Searching instances... %d scripts found.",
                        #targets
                    ),
                    "SCANNING"
                )
                task.wait()
            end
        end

        table.sort(targets, function(a, b)
            return a.path < b.path
        end)

        DecompilerState.total = #targets
        updateDecompilerGui(
            "Decompiling",
            0,
            #targets,
            string.format(
                "Found %d LocalScripts and %d ModuleScripts.",
                DecompilerState.localScripts,
                DecompilerState.moduleScripts
            ),
            "SCANNING"
        )

        for index, item in ipairs(targets) do
            if DecompilerState.stopRequested then
                break
            end

            local rawBytecode = getRawBytecode(item.instance)
            local duplicatePath = nil
            local duplicateKind = nil
            local failureReason = nil
            local sourceText = nil
            local resultStatus = nil

            if rawBytecode and successfulBytecode[rawBytecode] then
                duplicatePath = successfulBytecode[rawBytecode]
                duplicateKind = "validated"
                DecompilerState.duplicates += 1
            elseif rawBytecode and partialBytecode[rawBytecode] then
                duplicatePath = partialBytecode[rawBytecode]
                duplicateKind = "partial"
                DecompilerState.duplicates += 1
            elseif rawBytecode and failedBytecode[rawBytecode] then
                failureReason = failedBytecode[rawBytecode]
                DecompilerState.failures += 1
                failures[#failures + 1] = string.format(
                    "[%s] %s\n%s",
                    item.kind,
                    item.path,
                    failureReason
                )
            else
                local callOk, result = pcall(decompileFunction, item.instance)
                local quality = "FAILED"
                local qualityReason
                if not callOk then
                    failureReason = "Decompiler call error: " .. tostring(result)
                    resultStatus = "FAILED"
                else
                    quality, qualityReason = assessDecompiledSource(result)
                    resultStatus = quality
                    sourceText = result
                end

                if failureReason or quality == "FAILED" then
                    failureReason = failureReason or qualityReason or "Decompiler failed without a reason."
                    DecompilerState.failures += 1
                    failures[#failures + 1] = string.format(
                        "[%s] %s\n%s",
                        item.kind,
                        item.path,
                        failureReason
                    )
                    if rawBytecode then
                        failedBytecode[rawBytecode] = failureReason
                    end
                    disassemblyDiagnostics[#disassemblyDiagnostics + 1] = string.format(
                        "\n\n============================================================\n[%s] %s\nReason: %s\n============================================================\n%s",
                        item.kind,
                        item.path,
                        failureReason,
                        buildDisassemblyDiagnostic(rawBytecode)
                    )
                elseif quality == "PARTIAL" then
                    DecompilerState.partials += 1
                    if rawBytecode then
                        partialBytecode[rawBytecode] = item.path
                    end
                    partialOutput[#partialOutput + 1] = string.format(
                        "\n\n============================================================\n[%s] %s\nValidation: PARTIAL / UNVERIFIED\nReason:\n%s\n============================================================\n%s",
                        item.kind,
                        item.path,
                        tostring(qualityReason),
                        sourceText
                    )
                    disassemblyDiagnostics[#disassemblyDiagnostics + 1] = string.format(
                        "\n\n============================================================\n[%s] %s\nPartial-output diagnostics\n============================================================\n%s",
                        item.kind,
                        item.path,
                        buildDisassemblyDiagnostic(rawBytecode)
                    )
                else
                    DecompilerState.exported += 1
                    if rawBytecode then
                        successfulBytecode[rawBytecode] = item.path
                    end
                    output[#output + 1] = string.format(
                        "\n\n============================================================\n[%s] %s\nValidation: Luau syntax passed; semantics not guaranteed\n============================================================\n%s",
                        item.kind,
                        item.path,
                        sourceText
                    )
                end
            end
            DecompilerState.current = index

            local activity
            if duplicatePath then
                activity = string.format("Duplicate %s bytecode skipped: %s", duplicateKind or "", item.path)
            elseif failureReason then
                activity = string.format("Failed: %s", item.path)
            elseif resultStatus == "PARTIAL" then
                activity = string.format("Partial / unverified: %s", item.path)
            else
                activity = string.format("Validated: %s", item.path)
            end

            if index % 3 == 0 or index == #targets then
                updateDecompilerGui(
                    "Decompiling",
                    index,
                    #targets,
                    string.format(
                        "%s\nValidated: %d | Partial: %d | Duplicates: %d | Errors: %d",
                        activity,
                        DecompilerState.exported,
                        DecompilerState.partials,
                        DecompilerState.duplicates,
                        DecompilerState.failures
                    ),
                    "SCANNING"
                )
            end

            if index % DecompilerSettings.yieldEvery == 0 then
                task.wait()
            end
        end

        local cancelled = DecompilerState.stopRequested
        -- Report layout follows the requested plain-text report style.
        -- This formatter does not enumerate remote endpoints, remote payloads,
        -- hidden connections, or game-wide attributes. Those sections are
        -- explicitly marked as not collected rather than implying they are empty.
        local decompiledCount = #output + #partialOutput
        local report = {
            "__   __ ______ _      ____  __",
            "\\ \\ / /|  ____| |    / __ \\ / /",
            " \\ V / | |__  | |   | |  | / /",
            "  > <  |  __| | |   | |  | \\ \\",
            " / . \\ | |____| |___| |__| |\\ \\",
            "/_/ \\_\\|______|______\\____/ |_\\",
            "             VELOX DECOMPILER V18",
            "Generated: " .. os.date("%Y-%m-%d %H:%M:%S"),
            "Status: " .. (cancelled and "Cancelled (partial report)" or "Completed"),
            "Scope: Client-visible LocalScripts and ModuleScripts only; server-only source is unavailable here.",
            "Reconstructed source may differ from the original; syntax checks do not prove equivalent behavior.",
            "",
            string.format(
                "Decompiled (%d) scripts, failed (%d), duplicates skipped (%d)",
                decompiledCount,
                DecompilerState.failures,
                DecompilerState.duplicates
            ),
            "-- Anticheat status: Not assessed.",
            "-- Scope: Only inspect scripts and projects you own or are authorized to review.",
            "",
            "---- Remotes ----",
            "-- Remote inventory was not collected by this report formatter.",
            "",
            "---- Remote References ----",
            "-- Remote-call details and argument payloads are not exported as a separate index.",
            "",
            "---- Nil Instances (Hidden Connections) ----",
            "-- Hidden-connection and nil-instance metadata was not collected.",
            "",
            "---- Attributes ----",
            "-- Game-wide instance attributes were not collected.",
            "",
            "---- Source Code ----",
            "-- Reconstructed output; syntax validation does not prove semantic equivalence.",
        }

        if #output == 0 then
            report[#report + 1] = "\n-- No source sections passed syntax validation."
        else
            for _, section in ipairs(output) do
                report[#report + 1] = section
            end
        end

        report[#report + 1] = "\n\n---- Partial / Unverified Source ----"
        if #partialOutput == 0 then
            report[#report + 1] = "None."
        else
            for _, section in ipairs(partialOutput) do
                report[#report + 1] = section
            end
        end

        report[#report + 1] = "\n\n---- Decompilation Failures ----"
        if #failures == 0 then
            report[#report + 1] = "None."
        else
            for _, failure in ipairs(failures) do
                report[#report + 1] = failure
            end
        end

        report[#report + 1] = "\n\n---- Bytecode Diagnostics ----"
        if #disassemblyDiagnostics == 0 then
            report[#report + 1] = "No failure diagnostics were generated."
        else
            for _, section in ipairs(disassemblyDiagnostics) do
                report[#report + 1] = section
            end
        end

        local finalText = table.concat(report, "\n")
        updateDecompilerGui(
            "Saving",
            DecompilerState.current,
            DecompilerState.total,
            "Saving " .. DecompilerSettings.outputFile .. "...",
            "SCANNING"
        )

        local saveOk, saveError = pcall(writefile, DecompilerSettings.outputFile, finalText)
        DecompilerState.running = false

        if not saveOk then
            updateDecompilerGui(
                "Save failed",
                DecompilerState.current,
                DecompilerState.total,
                "Could not save output: " .. tostring(saveError),
                "ERROR"
            )
            return
        end

        updateDecompilerGui(
            cancelled and "Cancelled" or "Complete",
            DecompilerState.current,
            DecompilerState.total,
            string.format(
                "Saved %s (%d characters). Validated: %d | Partial: %d | Errors: %d.",
                DecompilerSettings.outputFile,
                #finalText,
                DecompilerState.exported,
                DecompilerState.partials,
                DecompilerState.failures
            ),
            cancelled and "CANCELLED" or "COMPLETE"
        )

        print(string.format(
            "[Velox Decompiler V18] %s | validated: %d | partial: %d | duplicates: %d | failures: %d | file: %s",
            cancelled and "Cancelled" or "Complete",
            DecompilerState.exported,
            DecompilerState.partials,
            DecompilerState.duplicates,
            DecompilerState.failures,
            DecompilerSettings.outputFile
        ))
    end)

    return true
end

DecompilerEnvironment.startAutoDecompile = startAutoDecompile

local guiOk, guiError = pcall(buildDecompilerGui)
if not guiOk then
    warn("[Velox Decompiler] GUI creation failed: " .. tostring(guiError))
else
    updateDecompilerGui(
        "Ready",
        0,
        0,
        "V18: Report-style export with validated, partial, and failure sections.",
        "READY"
    )
end

if DecompilerSettings.autoStart then
    task.spawn(function()
        task.wait(0.75)
        local ok, result = pcall(startAutoDecompile)
        if not ok then
            DecompilerState.running = false
            updateDecompilerGui("Error", 0, 0, tostring(result), "ERROR")
            warn("[Velox Decompiler] " .. tostring(result))
        end
    end)
end
