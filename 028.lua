local StartupEnvironment = (type(getgenv) == "function" and getgenv()) or _G
local OriginalExecutorDecompiler = nil
if type(StartupEnvironment) == "table" then
    local cachedNative = rawget(StartupEnvironment, "__VELOX_NATIVE_DECOMPILER")
    if type(cachedNative) == "function" then
        OriginalExecutorDecompiler = cachedNative
    elseif rawget(StartupEnvironment, "__VELOX_HUB_DECOMPILER_ACTIVE") ~= true then
        local existingDecompiler = rawget(StartupEnvironment, "decompile")
        local looksLikeVelox = false
        if type(existingDecompiler) == "function" and type(debug) == "table" and type(debug.info) == "function" then
            local infoOk, sourceInfo = pcall(debug.info, existingDecompiler, "s")
            if infoOk and type(sourceInfo) == "string" then
                local loweredInfo = string.lower(sourceInfo)
                looksLikeVelox = loweredInfo:find("velox", 1, true) ~= nil
                    or loweredInfo:find("decompiler", 1, true) ~= nil
            end
        end
        if type(existingDecompiler) == "function" and not looksLikeVelox then
            OriginalExecutorDecompiler = existingDecompiler
            rawset(StartupEnvironment, "__VELOX_NATIVE_DECOMPILER", existingDecompiler)
        end
    end
end

local Config = {
    supportedVersions = {min = 3, max = 14},
    builtins = {},
    opcodeMeta = nil,
    fastcallNames = nil,
    debugMode = false,
    conservativeRegisters = true,
    nativeBackendMode = "fallback",
    cooperativeYieldFn = nil,
    enableAlternateRecovery = false,
    includePrototypeInspector = false,
}

local function cooperativeCheckpoint()
    local callback = Config.cooperativeYieldFn
    if type(callback) == "function" then
        callback()
    end
end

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
    self.cfgAnalyzed = false
    self._invalidRegisterWarning = false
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

local function parserPrint(...)
    if Config.debugMode and type(print) == "function" then
        print("[Velox Parser]", ...)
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
    local bytecodeLength = #bytecode

    local function canRead(at, byteCount)
        return type(at) == "number" and type(byteCount) == "number"
            and at >= 0 and byteCount >= 0 and at + byteCount <= bytecodeLength
    end

    local function skipBytes(byteCount)
        if not canRead(pos, byteCount) then return false end
        pos = pos + byteCount
        return true
    end

    local function readBoundedU8()
        if not canRead(pos, 1) then return nil end
        local value = readU8(bytecode, pos)
        pos = pos + 1
        return value
    end

    local function readBoundedVarInt()
        local startPos = pos
        local value, nextPos = readVarInt(bytecode, pos)
        if value == nil or nextPos == nil or nextPos <= startPos or nextPos > bytecodeLength then
            return nil
        end
        pos = nextPos
        return value
    end

    local function readBoundedVarInt64()
        local startPos = pos
        local value, nextPos = readVarInt64(bytecode, pos)
        if value == nil or nextPos == nil or nextPos <= startPos or nextPos > bytecodeLength then
            return nil
        end
        pos = nextPos
        return value
    end

    if version >= 12 then
        local protoSize = readBoundedVarInt()
        if protoSize == nil or protoSize < 5 or not canRead(pos, protoSize) then
            return nil
        end
        return pos + protoSize
    end

    if not skipBytes(4) then return nil end
    if version >= 4 then
        if not skipBytes(1) then return nil end
        local typeSize = readBoundedVarInt()
        if typeSize == nil or not skipBytes(typeSize) then return nil end
    end

    local instructionCount = readBoundedVarInt()
    if instructionCount == nil or instructionCount > math.floor((bytecodeLength - pos) / 4) then
        return nil
    end
    if not skipBytes(instructionCount * 4) then return nil end

    local constantCount = readBoundedVarInt()
    if constantCount == nil or constantCount > bytecodeLength - pos then
        return nil
    end

    for _ = 1, constantCount do
        local kind = readBoundedU8()
        if kind == nil then return nil end

        if kind == 0 then
        elseif kind == 1 then
            if not skipBytes(1) then return nil end
        elseif kind == 2 then
            if not skipBytes(8) then return nil end
        elseif kind == 3 or kind == 6 then
            if readBoundedVarInt() == nil then return nil end
        elseif kind == 4 then
            if not skipBytes(4) then return nil end
        elseif kind == 5 then
            local keyCount = readBoundedVarInt()
            if keyCount == nil or keyCount > bytecodeLength - pos then return nil end
            for _ = 1, keyCount do
                if readBoundedVarInt() == nil then return nil end
            end
        elseif kind == 7 then
            if not skipBytes(16) then return nil end
        elseif kind == 8 then
            local pairCount = readBoundedVarInt()
            if pairCount == nil or pairCount > math.floor((bytecodeLength - pos) / 5) then
                return nil
            end
            for _ = 1, pairCount do
                if readBoundedVarInt() == nil or not skipBytes(4) then return nil end
            end
        elseif kind == 9 then
            if not skipBytes(1) or readBoundedVarInt64() == nil then return nil end
        elseif kind == 10 then
            if readBoundedVarInt() == nil then return nil end
            local privateInstanceCount = readBoundedU8()
            local privateStaticCount = readBoundedU8()
            if privateInstanceCount == nil or privateStaticCount == nil then return nil end
            local propertyCount = readBoundedVarInt()
            local methodCount = readBoundedVarInt()
            if propertyCount == nil or methodCount == nil
                or propertyCount < privateInstanceCount or methodCount < privateStaticCount then
                return nil
            end
            local publicNameCount = (propertyCount - privateInstanceCount) + (methodCount - privateStaticCount)
            if publicNameCount > bytecodeLength - pos then return nil end
            for _ = 1, publicNameCount do
                if readBoundedVarInt() == nil then return nil end
            end
        elseif kind == 11 then
            if not skipBytes(32) then return nil end
        else
            return nil
        end
    end

    local childCount = readBoundedVarInt()
    if childCount == nil or childCount > bytecodeLength - pos then return nil end
    for _ = 1, childCount do
        if readBoundedVarInt() == nil then return nil end
    end

    if readBoundedVarInt() == nil or readBoundedVarInt() == nil then
        return nil
    end

    local hasLineInfo = readBoundedU8()
    if hasLineInfo == nil then return nil end
    if hasLineInfo == 1 then
        local lineGapLog2 = readBoundedU8()
        if lineGapLog2 == nil or lineGapLog2 > 24 then return nil end
        local intervals = instructionCount > 0
            and (bit_rshift(instructionCount - 1, lineGapLog2) + 1) or 0
        if not skipBytes(instructionCount + intervals * 4) then return nil end
    end

    local hasDebugInfo = readBoundedU8()
    if hasDebugInfo == nil then return nil end
    if hasDebugInfo == 1 then
        local localCount = readBoundedVarInt()
        if localCount == nil or localCount > math.floor((bytecodeLength - pos) / 4) then
            return nil
        end
        for _ = 1, localCount do
            if readBoundedVarInt() == nil or readBoundedVarInt() == nil
                or readBoundedVarInt() == nil or not skipBytes(1) then
                return nil
            end
        end

        local upvalueCount = readBoundedVarInt()
        if upvalueCount == nil or upvalueCount > bytecodeLength - pos then return nil end
        for _ = 1, upvalueCount do
            if readBoundedVarInt() == nil then return nil end
        end
    end

    if version >= 11 then
        local feedbackCount = readBoundedVarInt()
        if feedbackCount == nil or feedbackCount > math.floor((bytecodeLength - pos) / 2) then
            return nil
        end
        for _ = 1, feedbackCount do
            if readBoundedU8() == nil or readBoundedVarInt() == nil then
                return nil
            end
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
        if typesVersion == nil then
            return nil, "truncated type encoding version"
        end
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
    if stringCount > #bytecode - pos then
        return nil, "string count exceeds remaining bytecode capacity"
    end
    for stringIndex = 1, stringCount do
        local len, stringPos = readVarInt(bytecode, pos)
        if len == nil then
            addDebugComment("determineEncodingKey: Failed to read string length")
            return nil, "failed to read string length at index " .. tostring(stringIndex)
        end
        pos = stringPos
        if len > #bytecode - pos then
            return nil, "truncated string data at index " .. tostring(stringIndex)
        end
        pos += len
    end
    if typesVersion == 3 then
        local idx = readU8(bytecode, pos)
        if idx == nil then
            return nil, "truncated userdata type-name table"
        end
        pos += 1
        while idx ~= 0 do
            local typeNameIndex, typeNamePos = readVarInt(bytecode, pos)
            if typeNameIndex == nil or typeNamePos == nil or typeNamePos <= pos
                or typeNameIndex < 1 or typeNameIndex > stringCount then
                return nil, "invalid or truncated userdata type-name string reference"
            end
            pos = typeNamePos
            idx = readU8(bytecode, pos)
            if idx == nil then
                return nil, "truncated userdata type-name table terminator"
            end
            pos += 1
        end
    end
    local protoCount
    protoCount, pos = readVarInt(bytecode, pos)
    if not protoCount or protoCount < 1 then
        addDebugCommentf("determineEncodingKey: Invalid proto count %d", protoCount or 0)
        return nil, "invalid proto count: " .. tostring(protoCount or 0)
    end
    if protoCount > #bytecode - pos then
        return nil, "proto count exceeds remaining bytecode capacity"
    end
    addDebugCommentf("determineEncodingKey: Proto count = %d", protoCount)
    local starts = table.create(protoCount)
    local protoBoundaries = table.create(protoCount)
    for i = 1, protoCount do
        starts[i] = pos
        pos = skipProto(bytecode, pos, version)
        if not pos or pos <= starts[i] or pos > #bytecode then
            addDebugCommentf("determineEncodingKey: Failed to skip proto %d", i - 1)
            return nil, "failed to skip proto " .. tostring(i - 1)
        end
        protoBoundaries[i] = pos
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
        addDebugComment("determineEncodingKey: Bytecode appears unencoded; using identity opcode transform")
        return 1, nil, protoBoundaries
    end
    if bit_band(wire * 203, 0xFF) == 65 then
        addDebugComment("determineEncodingKey: Encoding key = 203 (standard)")
        return 203, nil, protoBoundaries
    end
    for key = 3, 255, 2 do
        if key ~= 203 and bit_band(wire * key, 0xFF) == 65 then
            addDebugCommentf("determineEncodingKey: Encoding key = %d (non-standard)", key)
            return key, nil, protoBoundaries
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
local function buildCFGFromProto(proto)
	if not proto or type(proto.instructions) ~= "table" then
		return {}
	end

	local wordCount = tonumber(proto.instructionCount) or 0
	if wordCount <= 0 then
		return {}
	end

	local byPc = {}
	local auxWordOwners = {}
	local ordered = {}
	proto.cfgWarnings = {}
	proto.cfgAnalyzed = true
	proto._invalidRegisterWarning = false

	for sourceIndex, sourceData in ipairs(proto.instructions) do
		if sourceIndex % 256 == 0 then cooperativeCheckpoint() end
		local rawWordPc = tonumber(sourceData.wordPc)
		if not rawWordPc and sourceData.insn then
			rawWordPc = tonumber(sourceData.insn.pc) and (tonumber(sourceData.insn.pc) + 1) or nil
		end
		local pc = rawWordPc and (rawWordPc - 1) or nil
		local wordLength = (sourceData.meta and sourceData.meta.aux) and 2 or 1

		if pc == nil or pc < 0 or pc >= wordCount or byPc[pc] then
			table_insert(proto.cfgWarnings, "Invalid or duplicate instruction word PC: " .. tostring(rawWordPc))
		else
			local data = {
				insn = sourceData.insn,
				aux = sourceData.aux,
				meta = sourceData.meta,
				pc = pc,
				wordPc = rawWordPc,
				wordLength = wordLength,
				ssaVersions = sourceData.ssaVersions,
				variable = sourceData.variable,
				ssaVersion = sourceData.ssaVersion,
				ssaReg = sourceData.ssaReg,
			}
			byPc[pc] = data
			ordered[#ordered + 1] = data
			if wordLength == 2 then
				auxWordOwners[pc + 1] = pc
			end
		end
	end

	table.sort(ordered, function(a, b)
		return a.pc < b.pc
	end)

	if #ordered == 0 then
		return {}
	end

	local unconditionalJumps = {
		JUMP = true,
		JUMPBACK = true,
		JUMPX = true,
		FORGPREP = true,
		FORGPREP_INEXT = true,
		FORGPREP_NEXT = true,
	}
	local conditionalJumps = {
		JUMPIF = true,
		JUMPIFNOT = true,
		JUMPIFEQ = true,
		JUMPIFLE = true,
		JUMPIFLT = true,
		JUMPIFNOTEQ = true,
		JUMPIFNOTLE = true,
		JUMPIFNOTLT = true,
		JUMPXEQKNIL = true,
		JUMPXEQKB = true,
		JUMPXEQKN = true,
		JUMPXEQKS = true,
		FORNPREP = true,
		FORNLOOP = true,
		FORGLOOP = true,
		CMPPROTO = true,
	}
	local fastCallOps = {
		FASTCALL = true,
		FASTCALL1 = true,
		FASTCALL2 = true,
		FASTCALL2K = true,
		FASTCALL3 = true,
		FASTPCALL = true,
	}

	local function getJumpTarget(data)
		local insn = data.insn
		if not insn then
			return nil
		end
		local name = insn.name
		if name == "JUMPX" then
			return data.pc + (insn.E or 0) + 1
		elseif unconditionalJumps[name] or conditionalJumps[name] then
			return data.pc + (insn.D or 0) + 1
		elseif fastCallOps[name] then
			return data.pc + (insn.C or 0) + 2
		elseif name == "LOADB" and (insn.C or 0) ~= 0 then
			return data.pc + (insn.C or 0) + 1
		end
		return nil
	end

	local function hasControlTarget(data)
		local name = data.insn and data.insn.name or ""

		return not fastCallOps[name] and getJumpTarget(data) ~= nil
	end

	local leaders = {}
	leaders[ordered[1].pc] = true

	for _, data in ipairs(ordered) do
		local name = data.insn and data.insn.name or ""
		local target = getJumpTarget(data)
		if target ~= nil and hasControlTarget(data) then
			if byPc[target] then
				leaders[target] = true
			elseif auxWordOwners[target] then
				table_insert(proto.cfgWarnings, string.format(
					"Branch at word PC %d targets AUX word %d owned by instruction %d",
					data.pc, target, auxWordOwners[target]
				))
			else
				table_insert(proto.cfgWarnings, string.format(
					"Branch at word PC %d targets missing/out-of-range instruction word PC %d (code words: %d)",
					data.pc, target, wordCount
				))
			end
		end

		if hasControlTarget(data) or name == "RETURN" then
			local nextPc = data.pc + data.wordLength
			if byPc[nextPc] then
				leaders[nextPc] = true
			end
		end
	end

	local blocks = {}
	local currentBlock
	for _, data in ipairs(ordered) do
		if leaders[data.pc] then
			if currentBlock then
				table_insert(blocks, currentBlock)
			end
			currentBlock = {
				startPc = data.pc,
				endPc = data.pc,
				instructions = {},
				successors = {},
				predecessors = {},
			}
		end

		if currentBlock then
			table_insert(currentBlock.instructions, data)
			currentBlock.endPc = data.pc
		end
	end
	if currentBlock then
		table_insert(blocks, currentBlock)
	end

	local pcToBlock = {}
	for _, block in ipairs(blocks) do
		for _, data in ipairs(block.instructions) do
			pcToBlock[data.pc] = block
		end
	end

	local function addEdge(fromBlock, toBlock)
		if not toBlock then
			return
		end
		for _, existing in ipairs(fromBlock.successors) do
			if existing == toBlock then
				return
			end
		end
		table_insert(fromBlock.successors, toBlock)
		table_insert(toBlock.predecessors, fromBlock)
	end

	for _, block in ipairs(blocks) do
		local lastData = block.instructions[#block.instructions]
		if lastData then
			local name = lastData.insn and lastData.insn.name or ""
			local target = getJumpTarget(lastData)
			local hasTarget = hasControlTarget(lastData)
			local nextPc = lastData.pc + lastData.wordLength
			local nextBlock = pcToBlock[nextPc]

			if unconditionalJumps[name] then
				addEdge(block, target and pcToBlock[target] or nil)
			elseif conditionalJumps[name] then
				addEdge(block, target and pcToBlock[target] or nil)
				addEdge(block, nextBlock)
			elseif name == "LOADB" and (lastData.insn.C or 0) ~= 0 then

				addEdge(block, target and pcToBlock[target] or nil)
			elseif name == "RETURN" then

			elseif hasTarget then
				addEdge(block, target and pcToBlock[target] or nil)
				addEdge(block, nextBlock)
			else
				addEdge(block, nextBlock)
			end
		end
	end

	return blocks
end
local copyTable
local tableEqual
local function computeDominators(blocks)
    local dominators = {}
    local reachable = {}
    local entry = blocks and blocks[1]
    if not entry then
        return dominators, reachable
    end

    local queue = {entry}
    local queueIndex = 1
    reachable[entry] = true
    while queueIndex <= #queue do
        if queueIndex % 128 == 0 then cooperativeCheckpoint() end
        local current = queue[queueIndex]
        queueIndex = queueIndex + 1
        for _, successor in ipairs(current.successors or {}) do
            if successor and not reachable[successor] then
                reachable[successor] = true
                queue[#queue + 1] = successor
            end
        end
    end

    local allReachable = {}
    for blockIndex, block in ipairs(blocks) do
        if blockIndex % 128 == 0 then cooperativeCheckpoint() end
        if reachable[block] then
            allReachable[block] = true
        end
    end

    for blockIndex, block in ipairs(blocks) do
        if blockIndex % 64 == 0 then cooperativeCheckpoint() end
        dominators[block] = {}
        if block == entry or not reachable[block] then
            dominators[block][block] = true
        else
            for reachableBlock in pairs(allReachable) do
                dominators[block][reachableBlock] = true
            end
        end
    end

    local changed = true
    local passCount = 0
    -- Dominator sets converge monotonically in at most O(V) passes for a finite CFG.
    -- The previous V^2 cap allowed pathological functions to consume excessive CPU.
    local maxPasses = math.max(1, #blocks + 1)
    while changed and passCount < maxPasses do
        if passCount % 2 == 0 then cooperativeCheckpoint() end
        changed = false
        passCount = passCount + 1

        for blockIndex, block in ipairs(blocks) do
            if blockIndex % 32 == 0 then cooperativeCheckpoint() end
            if block ~= entry and reachable[block] then
                local intersection = nil
                for _, predecessor in ipairs(block.predecessors or {}) do
                    if reachable[predecessor] then
                        if not intersection then
                            intersection = copyTable(dominators[predecessor] or {})
                        else
                            local intersectionIndex = 0
                            for candidate in pairs(intersection) do
                                intersectionIndex += 1
                                if intersectionIndex % 1024 == 0 then cooperativeCheckpoint() end
                                if not (dominators[predecessor] and dominators[predecessor][candidate]) then
                                    intersection[candidate] = nil
                                end
                            end
                        end
                    end
                end

                local nextSet = intersection or {}
                nextSet[block] = true
                if not tableEqual(dominators[block], nextSet) then
                    dominators[block] = nextSet
                    changed = true
                end
            end
        end
    end

    if changed then
        for blockIndex, block in ipairs(blocks) do
            if blockIndex % 64 == 0 then cooperativeCheckpoint() end
            if reachable[block] then
                block.dominatorWarning = "Dominator analysis reached its iteration limit."
            end
        end
    end

    return dominators, reachable
end
local function computeImmediateDominators(blocks, dominators, reachable)
    local idom = {}
    local dominatorDepth = {}

    -- Precompute each node's dominator-set size once. Strict dominators of a node
    -- form a chain, so the deepest strict dominator is its immediate dominator.
    for _, candidate in ipairs(blocks) do
        if not reachable or reachable[candidate] then
            local depth = 0
            local depthIndex = 0
            for _ in pairs(dominators[candidate] or {}) do
                depth += 1
                depthIndex += 1
                if depthIndex % 1024 == 0 then cooperativeCheckpoint() end
            end
            dominatorDepth[candidate] = depth
        end
    end

    for blockIndex, block in ipairs(blocks) do
        if not reachable or reachable[block] then
            local bestCandidate = nil
            local bestDepth = -1
            local candidateIndex = 0
            for candidate in pairs(dominators[block] or {}) do
                candidateIndex += 1
                if candidateIndex % 1024 == 0 then cooperativeCheckpoint() end
                if candidate ~= block and (not reachable or reachable[candidate]) then
                    local depth = dominatorDepth[candidate] or 0
                    if depth > bestDepth then
                        bestCandidate = candidate
                        bestDepth = depth
                    end
                end
            end
            if bestCandidate then
                idom[block] = bestCandidate
            end
            if blockIndex % 64 == 0 then
                cooperativeCheckpoint()
            end
        end
    end
    return idom
end
local function computeDominanceFrontier(blocks, idom, reachable)
    local frontier = {}
    for blockIndex, block in ipairs(blocks) do
        if blockIndex % 128 == 0 then cooperativeCheckpoint() end
        frontier[block] = {}
    end

    for blockIndex, block in ipairs(blocks) do
        if blockIndex % 32 == 0 then cooperativeCheckpoint() end
        if not reachable or reachable[block] then
            local predecessors = {}
            for _, predecessor in ipairs(block.predecessors or {}) do
                if not reachable or reachable[predecessor] then
                    predecessors[#predecessors + 1] = predecessor
                end
            end

            if #predecessors >= 2 then
                for _, predecessor in ipairs(predecessors) do
                    local runner = predecessor
                    local steps = 0
                    while runner and runner ~= idom[block] and steps <= #blocks do
                        if frontier[runner] then
                            frontier[runner][block] = true
                        end
                        runner = idom[runner]
                        steps = steps + 1
                    end
                end
            end
        end
    end
    return frontier
end
local function findBackEdges(blocks, dominators, reachable)
    local backEdges = {}
    for _, block in ipairs(blocks) do
        if not reachable or reachable[block] then
            for _, successor in ipairs(block.successors or {}) do

                if (not reachable or reachable[successor])
                    and dominators[block]
                    and dominators[block][successor] then
                    table_insert(backEdges, {from = block, to = successor})
                end
            end
        end
    end
    return backEdges
end
copyTable = function(t)
	local result = {}
	for k, v in pairs(t) do
		result[k] = v
	end
	return result
end
tableEqual = function(t1, t2)
	for k, v in pairs(t1) do
		if t2[k] ~= v then return false end
	end
	for k, v in pairs(t2) do
		if t1[k] ~= v then return false end
	end
	return true
end
local generateCode
local disassemble
local function getDebugNameForReg(proto, reg, pc)
    if not proto.locals then
        return nil
    end
    for _, localInfo in ipairs(proto.locals) do
        if localInfo.register == reg and localInfo.name and pc >= localInfo.startPc and pc <= localInfo.endPc then
            return localInfo.name
        end
    end
    return nil
end
local function getUniqueDebugNameForRegister(proto, registerIndex, requireEntryLocal)
    if not proto or proto.hasDebugInfo ~= true or type(proto.locals) ~= "table" then
        return nil
    end

    local recoveredName = nil
    for _, localInfo in ipairs(proto.locals) do
        local startsAtEntry = localInfo and tonumber(localInfo.startPc) == 0
        if localInfo and localInfo.register == registerIndex
            and (not requireEntryLocal or startsAtEntry)
            and isValidIdentifier(localInfo.name) then
            if recoveredName ~= nil and recoveredName ~= localInfo.name then

                return nil
            end
            recoveredName = localInfo.name
        end
    end
    return recoveredName
end

local function getStableParameterNames(childProto)
    local params = {}
    local used = {}
    local paramCount = tonumber(childProto and childProto.parameterCount) or 0
    for i = 0, paramCount - 1 do

        local baseName = getUniqueDebugNameForRegister(childProto, i, true) or ("p" .. tostring(i + 1))
        local name = baseName
        local suffix = 1
        while used[name] do
            suffix = suffix + 1
            name = baseName .. "_" .. tostring(suffix)
        end
        used[name] = true
        params[#params + 1] = name
    end
    return params
end

local function getRegisterCount(proto, blocks)
    local count = tonumber(proto and proto.maxStackSize) or 0
    local parameterCount = tonumber(proto and proto.parameterCount) or 0
    count = math.max(count, parameterCount)
    if count <= 0 then
        local maxRegister = -1
        for _, block in ipairs(blocks or {}) do
            for _, insnData in ipairs(block.instructions or {}) do
                local insn = insnData and insnData.insn
                if insn then
                    for _, operand in pairs({insn.A, insn.B, insn.C}) do
                        if type(operand) == "number" and operand >= 0 and operand <= 254 and operand % 1 == 0 then
                            maxRegister = math.max(maxRegister, operand)
                        end
                    end
                end
            end
        end
        count = math.max(parameterCount, maxRegister + 1)
    end
    return math.max(0, math.min(255, count))
end

local function buildParamList(childProto, decoded)
    local params = getStableParameterNames(childProto)
    if childProto and childProto.isVararg then
        params[#params + 1] = "..."
    end
    return table_concat(params, ", ")
end
local decompileProtoBody
local function structureBlock(block, blocks, idom, frontier, backEdges, visited, indent, trackedValues, strings, proto, regNames, decoded, upvalueMapping, ssaVariables, pendingSelfCalls)
        cooperativeCheckpoint()
		if not block then
			return "-- structureBlock: block is nil"
		end
		pendingSelfCalls = pendingSelfCalls or {}
		local regValues = {}
		local regContents = {}
        if Config.conservativeRegisters then
            local registerCount = tonumber(proto and proto._veloxRegisterCount) or 0
            for registerIndex = 0, registerCount - 1 do
                regValues[registerIndex] = true
                local stableName = regNames[registerIndex] or ("r" .. tostring(registerIndex))
                regNames[registerIndex] = stableName
                regValues[stableName] = true
            end
        end
		if visited[block] then
			return ""
		end
		visited[block] = true
		local lines = {}
		local indentStr = string_rep("  ", indent)
	local currentSSAVersions = {}
	local maxStackSize = tonumber(proto and proto.maxStackSize)
	local function getReg(r, insnSSAVersions)
		if type(r) ~= "number" or r < 0 or r > 254 or r % 1 ~= 0
            or (maxStackSize ~= nil and r >= maxStackSize) then
			local warning = string.format("Invalid register operand passed to source reconstruction: %s (max stack size: %s)", tostring(r), tostring(maxStackSize or "unknown"))
			proto.cfgWarnings = proto.cfgWarnings or {}
			if not proto._invalidRegisterWarning then
				table_insert(proto.cfgWarnings, warning)
				proto._invalidRegisterWarning = true
			end
			return "__VELOX_INVALID_REGISTER"
		end
        if Config.conservativeRegisters then
            local stableName = regNames[r] or ("r" .. tostring(r))
            regNames[r] = stableName
            regValues[r] = true
            regValues[stableName] = true
            return stableName
        end
		if regValues[r] and type(regValues[r]) == "string" then
			return regValues[r]
		end

		if insnSSAVersions and insnSSAVersions[r] then
			local sourceSSAVersion = insnSSAVersions[r]
			if ssaVariables then
				local varKey = r .. "_" .. sourceSSAVersion
				if ssaVariables[varKey] then
					local varName = ssaVariables[varKey].name
					if not regValues[r] then
						regValues[r] = varName
					end
					if not regValues[varName] then
						regValues[varName] = true
					end
					return varName
				end
			end
		end

		if ssaVariables then
			local targetSSAVersion = currentSSAVersions[r]
			if targetSSAVersion then
				local varKey = r .. "_" .. targetSSAVersion
				if ssaVariables[varKey] then
					local varName = ssaVariables[varKey].name
					if not regValues[r] then
						regValues[r] = varName
					end
					if not regValues[varName] then
						regValues[varName] = true
					end
					return varName
				end
			end
		end

		if not regNames[r] then
			regNames[r] = "r" .. tostring(r)
		end
		if not regValues[r] then
			regValues[r] = true
			regValues[regNames[r]] = true
		end
		return regNames[r]
	end
	local function getRegContent(r)
		if regContents[r] and type(regContents[r]) == "string" then
			return regContents[r]
		end
		return getReg(r)
	end
	local function getUpvalName(upvalIndex)
		if upvalueMapping and upvalueMapping[upvalIndex] then
			return upvalueMapping[upvalIndex]
		end
		local upvalName = proto and proto.upvalues and proto.upvalues[upvalIndex + 1] and proto.upvalues[upvalIndex + 1].name
		if upvalName then
			return upvalName
		end
		return ("_upval" .. tostring(upvalIndex))
	end
	local function stringAt(strings, idx)
		if idx == nil then
			return nil
		end
		return strings[idx + 1]
	end
	local loopInfo = nil
	for _, edge in ipairs(backEdges) do
		if edge.to == block then
			loopInfo = {header = block, latching = edge.from}
			break
		end
	end
	local lastInsn = block.instructions[#block.instructions]
	local isConditional = lastInsn and lastInsn.insn.name and (lastInsn.insn.name == "JUMPIF" or lastInsn.insn.name == "JUMPIFNOT" or
		lastInsn.insn.name:sub(1, 6) == "JUMPIF" or lastInsn.insn.name:sub(1, 6) == "JUMPX")
	local skipNext = {}
	for idx, insnData in ipairs(block.instructions) do
        if idx % 128 == 0 then cooperativeCheckpoint() end
		if skipNext[idx] then
			continue
		end
		local insn = insnData.insn
		local n = insn.name
		if n == "NEWCLOSURE" then
			local A = insn.A or 0
			local D = insn.D or 0
			local directAssign = insnData.directTableAssign
			local captureInfos = {}
			local captureLabels = {}
			local valueCaptureDeclarations = {}
			local captureCount = 0
			local hasUnknownCaptureType = false
			local nextIdx = idx + 1

			while nextIdx <= #block.instructions and captureCount < 255 do
				local captureData = block.instructions[nextIdx]
				local captureInsn = captureData and captureData.insn
				if not captureInsn or captureInsn.name ~= "CAPTURE" then
					break
				end

				local captureType = captureInsn.A or 0
				local sourceIndex = captureInsn.B or 0
				local captureName
				local captureKind

				if captureType == 0 then
					captureKind = "VAL"
					local sourceName = getReg(sourceIndex, captureData.ssaVersions or insnData.ssaVersions)
					local aliasBase = string_format("__velox_capture_p%s_pc%s_%d",
						tostring(proto and proto.index or 0), tostring(insn.pc or A), captureCount)
					local aliasName = aliasBase
					local aliasSuffix = 1
					while regNames and regNames._usedNames and regNames._usedNames[aliasName] do
						aliasSuffix += 1
						aliasName = aliasBase .. "_" .. tostring(aliasSuffix)
					end
					if regNames and regNames._usedNames then
						regNames._usedNames[aliasName] = true
					end
					valueCaptureDeclarations[#valueCaptureDeclarations + 1] =
						indentStr .. "local " .. aliasName .. " = " .. tostring(sourceName)
					captureName = aliasName
				elseif captureType == 1 then
					captureKind = "REF"
					captureName = getReg(sourceIndex, captureData.ssaVersions or insnData.ssaVersions)
				elseif captureType == 2 then
					captureKind = "UPVAL"
					captureName = getUpvalName(sourceIndex)
				else
					hasUnknownCaptureType = true
					captureKind = "UNKNOWN"
					captureName = "_capture" .. tostring(captureCount)
				end

				captureInfos[#captureInfos + 1] = {
					kind = captureKind,
					name = captureName,
					source = sourceIndex,
					type = captureType,
				}
				captureLabels[#captureLabels + 1] = captureKind .. "(" .. tostring(captureName) .. ")"
				skipNext[nextIdx] = true
				captureCount = captureCount + 1
				nextIdx = nextIdx + 1
			end

			local childId = proto.children and proto.children[D + 1]
			local childProto = decoded and decoded.protos and childId ~= nil and decoded.protos[childId + 1]
			local upvalueMapping = {}
			local closureDiagnostic = nil

			if childProto then
				local childUpvalues = childProto.upvalues or {}
				local expectedUpvalues = tonumber(childProto.upvalueCount) or #childUpvalues
				for upvalueIndex = 0, expectedUpvalues - 1 do
					local capture = captureInfos[upvalueIndex + 1]
					local debugUpvalue = childUpvalues[upvalueIndex + 1]
					local mappedName = capture and capture.name
					if not mappedName and debugUpvalue and debugUpvalue.name then
						mappedName = debugUpvalue.name
					end
					upvalueMapping[upvalueIndex] = mappedName or ("_upval" .. tostring(upvalueIndex))
				end

				if #captureInfos ~= expectedUpvalues then
					closureDiagnostic = string.format(
						"-- VELOX_UNVERIFIED_CAPTURE_MAP: child expects %d upvalues; %d CAPTURE instructions were recovered.",
						expectedUpvalues,
						#captureInfos
					)
				elseif hasUnknownCaptureType then
					closureDiagnostic = "-- VELOX_UNVERIFIED_CAPTURE_MAP: an unsupported CAPTURE type was encountered."
				end
			end

			local function getClosureTarget()
				if not directAssign then
					return nil
				end
				local tableReg = directAssign.tableReg
				local base = getReg(tableReg, insnData.ssaVersions)
				local field = resolveConstString(proto and proto.constants, directAssign.field)
				if field and isValidIdentifier(field) then
					return base .. "." .. field
				end
				local key = field and string_format("%q", field) or ("K[" .. tostring(directAssign.field) .. "]")
				return base .. "[" .. key .. "]"
			end

			local target = getClosureTarget()
			local captureComment = #captureLabels > 0
				and (" --[[ captures: " .. table_concat(captureLabels, ", ") .. " ]] ")
				or ""

			if childProto then
				for _, captureDeclaration in ipairs(valueCaptureDeclarations) do
					table_insert(lines, captureDeclaration)
				end
				if closureDiagnostic then
					table_insert(lines, indentStr .. closureDiagnostic)
				end
				local paramList = buildParamList(childProto, decoded)
				if target then
					table_insert(lines, indentStr .. target .. " = function(" .. paramList .. ")" .. captureComment)
				else
					local declPrefix = regValues[A] and "" or "local "
					regValues[A] = true
					regContents[A] = nil
					table_insert(lines, indentStr .. declPrefix .. getReg(A, insnData.ssaVersions) .. " = function(" .. paramList .. ")" .. captureComment)
				end

				local bodyCode = decompileProtoBody(childProto, decoded, indent + 1, upvalueMapping)
				if bodyCode ~= "" then
					table_insert(lines, bodyCode)
				end
				table_insert(lines, indentStr .. "end")
			else
				local missingProto = "-- VELOX_MISSING_CHILD_PROTO: NEWCLOSURE child index " .. tostring(D) .. " could not be resolved."
				table_insert(lines, indentStr .. missingProto)
				if target then
					table_insert(lines, indentStr .. target .. " = function()")
				else
					local declPrefix = regValues[A] and "" or "local "
					regValues[A] = true
					table_insert(lines, indentStr .. declPrefix .. getReg(A, insnData.ssaVersions) .. " = function()")
				end
				table_insert(lines, indentStr .. "  -- child function body unavailable")
				table_insert(lines, indentStr .. "end")
			end

		elseif n == "DUPCLOSURE" then
			local A = insn.A or 0
			local D = insn.D or 0
			local directAssign = insnData.directTableAssign
			local childProto = nil
			local constEntry = proto.constants and proto.constants[D + 1]
			local closureIdx = constEntry and constEntry.type == "closure" and constEntry.value
			if closureIdx ~= nil then
				childProto = decoded and decoded.protos and decoded.protos[closureIdx + 1]
			end

			local upvalueMapping = {}
			local closureDiagnostic = nil
			if childProto then
				local childUpvalues = childProto.upvalues or {}
				local expectedUpvalues = tonumber(childProto.upvalueCount) or #childUpvalues
				local mappedCount = 0
				for upvalueIndex = 0, expectedUpvalues - 1 do
					local childDebugUpvalue = childUpvalues[upvalueIndex + 1]
					local parentDebugUpvalue = proto and proto.upvalues and proto.upvalues[upvalueIndex + 1]
					local mappedName = childDebugUpvalue and childDebugUpvalue.name
						or (parentDebugUpvalue and parentDebugUpvalue.name)
					if mappedName then
						mappedCount = mappedCount + 1
					end
					upvalueMapping[upvalueIndex] = mappedName or ("_upval" .. tostring(upvalueIndex))
				end
				if mappedCount < expectedUpvalues then
					closureDiagnostic = string.format(
						"-- VELOX_UNVERIFIED_CAPTURE_MAP: DUPCLOSURE has %d upvalues but only %d names were recovered.",
						expectedUpvalues,
						mappedCount
					)
				end
			end

			local function getDuplicateClosureTarget()
				if not directAssign then
					return nil
				end
				local tableReg = directAssign.tableReg
				local base = getReg(tableReg, insnData.ssaVersions)
				local field = resolveConstString(proto and proto.constants, directAssign.field)
				if field and isValidIdentifier(field) then
					return base .. "." .. field
				end
				local key = field and string_format("%q", field) or ("K[" .. tostring(directAssign.field) .. "]")
				return base .. "[" .. key .. "]"
			end

			local target = getDuplicateClosureTarget()
			if childProto then
				if closureDiagnostic then
					table_insert(lines, indentStr .. closureDiagnostic)
				end
				local paramList = buildParamList(childProto, decoded)
				if target then
					table_insert(lines, indentStr .. target .. " = function(" .. paramList .. ")")
				else
					local declPrefix = regValues[A] and "" or "local "
					regValues[A] = true
					regContents[A] = nil
					table_insert(lines, indentStr .. declPrefix .. getReg(A, insnData.ssaVersions) .. " = function(" .. paramList .. ")")
				end
				local bodyCode = decompileProtoBody(childProto, decoded, indent + 1, upvalueMapping)
				if bodyCode ~= "" then
					table_insert(lines, bodyCode)
				end
				table_insert(lines, indentStr .. "end")
			else
				local protoInfo = "DUPCLOSURE constant index " .. tostring(D)
				if closureIdx ~= nil then
					protoInfo = protoInfo .. " (child proto " .. tostring(closureIdx) .. ")"
				end
				table_insert(lines, indentStr .. "-- VELOX_MISSING_CHILD_PROTO: " .. protoInfo .. " could not be resolved.")
				if target then
					table_insert(lines, indentStr .. target .. " = function()")
				else
					local declPrefix = regValues[A] and "" or "local "
					regValues[A] = true
					table_insert(lines, indentStr .. declPrefix .. getReg(A, insnData.ssaVersions) .. " = function()")
				end
				table_insert(lines, indentStr .. "  -- child function body unavailable")
				table_insert(lines, indentStr .. "end")
			end
		else
			if insnData.ssaVersion and insnData.ssaReg then
				currentSSAVersions[insnData.ssaReg] = insnData.ssaVersion
			end
			local code = generateCode(insnData.insn, insnData, strings, regValues, trackedValues, proto, regNames, regContents, upvalueMapping, block, ssaVariables, pendingSelfCalls)
			if code then
				table_insert(lines, indentStr .. code)
			end
		end
		continue
	end
	if loopInfo then
		local firstInsn = block.instructions[1] and block.instructions[1].insn
		local isNumericFor = firstInsn and firstInsn.name == "FORNPREP"
		if isNumericFor then
			local A = firstInsn.A or 0
			local loopVar = getReg(A + 3, block.instructions[1] and block.instructions[1].ssaVersions)
			local start = getReg(A, block.instructions[1] and block.instructions[1].ssaVersions)
			local limit = getReg(A + 1, block.instructions[1] and block.instructions[1].ssaVersions)
			local step = getReg(A + 2, block.instructions[1] and block.instructions[1].ssaVersions)
			table_insert(lines, indentStr .. "for " .. loopVar .. " = " .. start .. ", " .. limit .. ", " .. step .. " do")
			local bodyBlocks = {}
			for _, succ in ipairs(block.successors) do
				if succ ~= loopInfo.latching then
					table_insert(bodyBlocks, succ)
				end
			end
			visited[loopInfo.latching] = true
			for _, bodyBlock in ipairs(bodyBlocks) do
				if not visited[bodyBlock] then
					local bodyCode = structureBlock(bodyBlock, blocks, idom, frontier, backEdges, visited, indent + 1, trackedValues, strings, proto, regNames, decoded, upvalueMapping, ssaVariables, pendingSelfCalls)
					if bodyCode ~= "" then
						table_insert(lines, bodyCode)
					end
				end
			end
			table_insert(lines, indentStr .. "end")
			return table_concat(lines, "\n")
		end
		local isGenericFor = firstInsn.name == "FORGPREP" or firstInsn.name == "FORGPREP_INEXT" or firstInsn.name == "FORGPREP_NEXT"
		if isGenericFor then
			local A = firstInsn.A or 0
			local loopVars = {}
			for i = 3, 7 do
				if regValues[A + i] or i == 3 then
					loopVars[#loopVars + 1] = getReg(A + i, block.instructions[1] and block.instructions[1].ssaVersions)
				end
			end

			for i = 0, 2 do
				if not regValues[A + i] then
					regValues[A + i] = true
				end
			end

			local regTableLiterals = {}
			for _, insnData in ipairs(block.instructions) do
				local insn = insnData.insn
				if insn.name == "DUPTABLE" then
					local constEntry = proto and proto.constants and proto.constants[insn.D + 1]
					if constEntry and (constEntry.type == "table+k" or constEntry.type == "table") then
						local items = {}
						if constEntry.type == "table+k" then
							for _, pair in ipairs(constEntry.value) do
								local key = pair.key and pair.key.value
								local val = pair.value and pair.value.value
								if key and val then
									if type(key) == "string" and isValidIdentifier(key) then
										items[#items + 1] = key .. " = " .. formatValue(val)
									else
										items[#items + 1] = "[" .. formatValue(key) .. "] = " .. formatValue(val)
									end
								end
							end
						elseif constEntry.type == "table" then
							for _, val in ipairs(constEntry.value) do
								items[#items + 1] = formatValue(val)
							end
						end
						if #items > 0 then
							regTableLiterals[insn.A] = "{" .. table_concat(items, ", ") .. "}"
						end
					end
				elseif insn.name == "NEWTABLE" then
					regTableLiterals[insn.A] = "{}"
				elseif insn.name == "SETLIST" then
					local targetReg = insn.A
					local sourceReg = insn.B
					local count = insn.C
					if count > 0 then
						count = count - 1
					end
					local items = {}
					for i = 0, count - 1 do
						local valReg = sourceReg + i
						local valStr = nil
						for _, insnData2 in ipairs(block.instructions) do
							local insn2 = insnData2.insn
							if insn2.A == valReg then
								if insn2.name == "LOADK" then
									local s = resolveConstString(proto and proto.constants, insn2.D)
									if s then
										valStr = '"' .. s .. '"'
										break
									end
								elseif insn2.name == "LOADN" then
									valStr = tostring(insn2.D)
									break
								elseif insn2.name == "LOADB" then
									valStr = insn2.B == 1 and "true" or "false"
									break
								end
							end
						end
						if not valStr then
							valStr = getReg(valReg, insnData.ssaVersions)
						end
						if valStr and valStr ~= "" then
							items[#items + 1] = valStr
						end
					end
					if #items > 0 then
						regTableLiterals[targetReg] = "{" .. table_concat(items, ", ") .. "}"
					end
				elseif insn.name == "MOVE" then
					if regTableLiterals[insn.B] then
						regTableLiterals[insn.A] = regTableLiterals[insn.B]
					end
				end
			end

			local function getIteratorLiteral(reg)
				return regTableLiterals[reg]
			end

			local iterFunc = getIteratorLiteral(A) or getReg(A, block.instructions[1] and block.instructions[1].ssaVersions)
			local iterState = getIteratorLiteral(A + 1) or getReg(A + 1, block.instructions[1] and block.instructions[1].ssaVersions)
			local iterConst = getIteratorLiteral(A + 2) or getReg(A + 2, block.instructions[1] and block.instructions[1].ssaVersions)

			for i = 3, 7 do
				if regValues[A + i] or i == 3 then
					if not regValues[A + i] then
						regValues[A + i] = true
					end
				end
			end

			local iterExpr
			local tableLiteral = getIteratorLiteral(A + 1)

			if tableLiteral then
				local isStandardIterator = false
				if iterFunc == "next" or iterFunc == "pairs" then
					isStandardIterator = true
				else
					for _, insnData in ipairs(block.instructions) do
						local insn = insnData.insn
						if insn.A == A then
							if insn.name == "LOADK" then
								local s = resolveConstString(proto and proto.constants, insn.D)
								if s == "next" or s == "pairs" then
									isStandardIterator = true
									break
								end
							elseif insn.name == "GETIMPORT" then
								local aux = insnData.aux or 0
								local constEntry = proto and proto.constants and proto.constants[insn.D + 1]
								if constEntry and constEntry.type == "import" then
									local importPath = constEntry.value
									if importPath and (importPath:match("next") or importPath:match("pairs")) then
										isStandardIterator = true
										break
									end
								end
							end
						end
					end
				end

				if isStandardIterator then
					iterExpr = tableLiteral
				else
					iterExpr = iterFunc .. ", " .. iterState .. ", " .. iterConst
				end
			else
				local stateIsNil = iterState == "nil" or (not regContents[A + 1] and not regTableLiterals[A + 1])
				local constIsNil = iterConst == "nil" or (not regContents[A + 2] and not regTableLiterals[A + 2])

				if stateIsNil and constIsNil then
					iterExpr = iterFunc
				elseif constIsNil then
					iterExpr = iterFunc .. ", " .. iterState
				else
					iterExpr = iterFunc .. ", " .. iterState .. ", " .. iterConst
				end
			end

			table_insert(lines, indentStr .. "for " .. table_concat(loopVars, ", ") .. " in " .. iterExpr .. " do")
			visited[loopInfo.latching] = true
			local bodyBlocks = {}
			for _, succ in ipairs(block.successors) do
				if succ ~= loopInfo.latching then
					table_insert(bodyBlocks, succ)
				end
			end
			for _, bodyBlock in ipairs(bodyBlocks) do
				if not visited[bodyBlock] then
					local bodyCode = structureBlock(bodyBlock, blocks, idom, frontier, backEdges, visited, indent + 1, trackedValues, strings, proto, regNames, decoded, upvalueMapping, ssaVariables, pendingSelfCalls)
					if bodyCode ~= "" then
						table_insert(lines, bodyCode)
					end
				end
			end
			table_insert(lines, indentStr .. "end")
			return table_concat(lines, "\n")
		end
		local latchingInsn = loopInfo.latching.instructions[#loopInfo.latching.instructions]
		local isWhile = latchingInsn and (latchingInsn.insn.name == "JUMPIF" or latchingInsn.insn.name == "JUMPIFNOT")

		local loopType = nil
		for _, insnData in ipairs(block.instructions) do
			if insnData.loopType then
				loopType = insnData.loopType
				break
			end
		end

		if loopType == "numeric_for" then

			local loopVar = getReg(A, block.instructions[1] and block.instructions[1].ssaVersions)
			local start = getReg(A + 1, block.instructions[1] and block.instructions[1].ssaVersions)
			local limit = getReg(A + 2, block.instructions[1] and block.instructions[1].ssaVersions)
			local step = getReg(A + 3, block.instructions[1] and block.instructions[1].ssaVersions)

			local forExpr = start .. ", " .. limit
			if step and step ~= "1" then
				forExpr = forExpr .. ", " .. step
			end

			table_insert(lines, indentStr .. "for " .. loopVar .. " = " .. forExpr .. " do")
			visited[loopInfo.latching] = true
			local bodyBlocks = {}
			for _, succ in ipairs(block.successors) do
				if succ ~= loopInfo.latching then
					table_insert(bodyBlocks, succ)
				end
			end
			for _, bodyBlock in ipairs(bodyBlocks) do
				if not visited[bodyBlock] then
					local bodyCode = structureBlock(bodyBlock, blocks, idom, frontier, backEdges, visited, indent + 1, trackedValues, strings, proto, regNames, decoded, upvalueMapping, ssaVariables, pendingSelfCalls)
					if bodyCode ~= "" then
						table_insert(lines, bodyCode)
					end
				end
			end
			table_insert(lines, indentStr .. "end")
			return table_concat(lines, "\n")
		elseif isWhile then
			local condReg = getReg(latchingInsn.insn.A, latchingInsn and latchingInsn.ssaVersions)
			local isNot = latchingInsn.insn.name == "JUMPIFNOT"
			local condition = isNot and ("not " .. condReg) or condReg
			table_insert(lines, indentStr .. "while " .. condition .. " do")
			visited[loopInfo.latching] = true
			local bodyBlocks = {}
			for _, succ in ipairs(block.successors) do
				if succ ~= loopInfo.latching then
					table_insert(bodyBlocks, succ)
				end
			end
			for _, bodyBlock in ipairs(bodyBlocks) do
				if not visited[bodyBlock] then
					local bodyCode = structureBlock(bodyBlock, blocks, idom, frontier, backEdges, visited, indent + 1, trackedValues, strings, proto, regNames, decoded, upvalueMapping, ssaVariables, pendingSelfCalls)
					if bodyCode ~= "" then
						table_insert(lines, bodyCode)
					end
				end
			end
			table_insert(lines, indentStr .. "end")
			return table_concat(lines, "\n")
		else
			table_insert(lines, indentStr .. "repeat")
			visited[loopInfo.latching] = true
			local bodyBlocks = {}
			for _, succ in ipairs(block.successors) do
				if succ ~= loopInfo.latching then
					table_insert(bodyBlocks, succ)
				end
			end
			for _, bodyBlock in ipairs(bodyBlocks) do
				if not visited[bodyBlock] then
					visited[bodyBlock] = true
					local bodyCode = structureBlock(bodyBlock, blocks, idom, frontier, backEdges, visited, indent + 1, trackedValues, strings, proto, regNames, decoded, upvalueMapping, ssaVariables, pendingSelfCalls)
					if bodyCode ~= "" then
						table_insert(lines, bodyCode)
					end
				end
			end
			local condReg = getReg(latchingInsn.insn.A, latchingInsn and latchingInsn.ssaVersions)
			local isNot = latchingInsn.insn.name == "JUMPIFNOT"
			local condition = isNot and ("not " .. condReg) or condReg
			table_insert(lines, indentStr .. "until " .. condition)
			return table_concat(lines, "\n")
		end
	end
	if isConditional and #block.successors == 2 then
		local thenBlock = block.successors[1]
		local elseBlock = block.successors[2]
		local condReg = nil
		local condition = nil

		local isSwitch = false
		local switchReg = nil
		for _, insnData in ipairs(block.instructions) do
			if insnData.isSwitchCase then
				isSwitch = true
				switchReg = insnData.switchReg
				break
			end
		end

		if isSwitch and switchReg then

			local switchVar = getReg(switchReg, lastInsn.ssaVersions)
			table_insert(lines, indentStr .. "if " .. switchVar .. " == " .. getReg(lastInsn.insn.A, lastInsn.ssaVersions) .. " then")
			visited[thenBlock] = true
			local thenCode = structureBlock(thenBlock, blocks, idom, frontier, backEdges, visited, indent + 1, trackedValues, strings, proto, regNames, decoded, upvalueMapping, ssaVariables, pendingSelfCalls)
			if thenCode ~= "" then
				table_insert(lines, thenCode)
			end
			table_insert(lines, indentStr .. "end")

			if not visited[elseBlock] then
				local elseCode = structureBlock(elseBlock, blocks, idom, frontier, backEdges, visited, indent, trackedValues, strings, proto, regNames, decoded, upvalueMapping, ssaVariables, pendingSelfCalls)
				if elseCode and elseCode ~= "" then
					table_insert(lines, elseCode)
				end
			end
			return table_concat(lines, "\n")
		end

		if lastInsn.insn.name == "JUMPIF" or lastInsn.insn.name == "JUMPIFNOT" then
			condReg = getReg(lastInsn.insn.A, lastInsn.ssaVersions)
			local isNot = lastInsn.insn.name == "JUMPIFNOT"
			condition = isNot and ("not " .. condReg) or condReg
		elseif lastInsn.insn.name and lastInsn.insn.name:sub(1, 6) == "JUMPIF" then
			local n = lastInsn.insn.name
			local A = lastInsn.insn.A or 0
			local auxWord = lastInsn.aux or 0
			local secondRegister = bit_band(auxWord, 0xFF)
			local reg1 = getReg(A, lastInsn.ssaVersions)
			local reg2 = getReg(secondRegister, lastInsn.ssaVersions)
			if n == "JUMPIFEQ" then
				condition = reg1 .. " == " .. reg2
			elseif n == "JUMPIFNOTEQ" then
				condition = reg1 .. " ~= " .. reg2
			elseif n == "JUMPIFLE" then
				condition = reg1 .. " <= " .. reg2
			elseif n == "JUMPIFLT" then
				condition = reg1 .. " < " .. reg2
			elseif n == "JUMPIFNOTLE" then
				condition = reg1 .. " > " .. reg2
			elseif n == "JUMPIFNOTLT" then
				condition = reg1 .. " >= " .. reg2
			end
		elseif lastInsn.insn.name and lastInsn.insn.name:sub(1, 8) == "JUMPXEQK" then
			local n = lastInsn.insn.name
			local A = lastInsn.insn.A or 0
			local auxWord = lastInsn.aux or 0
			local reg1 = getReg(A, lastInsn.ssaVersions)
			local rhs = "nil"
			if n == "JUMPXEQKB" then
				rhs = bit_band(auxWord, 0x1) ~= 0 and "true" or "false"
			elseif n == "JUMPXEQKN" then
				local constIndex = bit_band(auxWord, 0x00FFFFFF)
				local constEntry = proto and proto.constants and proto.constants[constIndex + 1]
				rhs = constEntry and constEntry.type == "number" and tostring(constEntry.value)
					or ("K[" .. tostring(constIndex) .. "]")
			elseif n == "JUMPXEQKS" then
				local constIndex = bit_band(auxWord, 0x00FFFFFF)
				local constString = resolveConstString(proto and proto.constants, constIndex)
				rhs = constString and string_format("%q", constString) or ("K[" .. tostring(constIndex) .. "]")
			end
			local isNot = bit_rshift(auxWord, 31) ~= 0
			condition = reg1 .. (isNot and " ~= " or " == ") .. rhs
		end
		if condition then
			local ternaryReg = nil
			local thenValue = nil
			local elseValue = nil
			if #thenBlock.instructions == 1 then
				local thenInsn = thenBlock.instructions[1].insn
				if thenInsn.name == "MOVE" or thenInsn.name == "LOADK" or thenInsn.name == "LOADN" or thenInsn.name == "LOADB" then
					ternaryReg = thenInsn.A
					if thenInsn.name == "MOVE" then
						thenValue = getReg(thenInsn.B, thenBlock.instructions[1] and thenBlock.instructions[1].ssaVersions)
					elseif thenInsn.name == "LOADK" then
						local s = resolveConstString(proto and proto.constants, thenInsn.D)
						thenValue = s and string_format("%q", s) or ("K[" .. tostring(thenInsn.D) .. "]")
					elseif thenInsn.name == "LOADN" then
						thenValue = tostring(thenInsn.D)
					elseif thenInsn.name == "LOADB" then
						thenValue = (thenInsn.B ~= 0) and "true" or "false"
					end
				end
			end
			if ternaryReg and #elseBlock.instructions == 1 then
				local elseInsn = elseBlock.instructions[1].insn
				if elseInsn.A == ternaryReg and (elseInsn.name == "MOVE" or elseInsn.name == "LOADK" or elseInsn.name == "LOADN" or elseInsn.name == "LOADB") then
					if elseInsn.name == "MOVE" then
						elseValue = getReg(elseInsn.B, elseBlock.instructions[1] and elseBlock.instructions[1].ssaVersions)
					elseif elseInsn.name == "LOADK" then
						local s = resolveConstString(proto and proto.constants, elseInsn.D)
						elseValue = s and string_format("%q", s) or ("K[" .. tostring(elseInsn.D) .. "]")
					elseif elseInsn.name == "LOADN" then
						elseValue = tostring(elseInsn.D)
					elseif elseInsn.name == "LOADB" then
						elseValue = (elseInsn.B ~= 0) and "true" or "false"
					end
				end
			end
			if ternaryReg and thenValue and elseValue then
				local prefix = ""
				if not regValues[ternaryReg] then
					prefix = "local "
					regValues[ternaryReg] = true
				end
				table_insert(lines, indentStr .. prefix .. getReg(ternaryReg) .. " = " .. condition .. " and " .. thenValue .. " or " .. elseValue)
				visited[thenBlock] = true
				visited[elseBlock] = true
				if #thenBlock.successors == 1 and not visited[thenBlock.successors[1]] then
					local succCode = structureBlock(thenBlock.successors[1], blocks, idom, frontier, backEdges, visited, indent, trackedValues, strings, proto, regNames, decoded, upvalueMapping, ssaVariables, pendingSelfCalls)
					if succCode ~= "" then
						table_insert(lines, succCode)
					end
				end
				return table_concat(lines, "\n")
			end
		end

		local thenCode = structureBlock(thenBlock, blocks, idom, frontier, backEdges, visited, indent + 1, trackedValues, strings, proto, regNames, decoded, upvalueMapping, ssaVariables, pendingSelfCalls)
		local elseCode = structureBlock(elseBlock, blocks, idom, frontier, backEdges, visited, indent + 1, trackedValues, strings, proto, regNames, decoded, upvalueMapping, ssaVariables, pendingSelfCalls)

		table_insert(lines, indentStr .. "if " .. condition .. " then")
		if thenCode ~= "" then
			table_insert(lines, thenCode)
		end
		local hasElse = false
		local commonSuccessor = nil
		for _, succ in ipairs(thenBlock.successors) do
			if succ == elseBlock then
				hasElse = true
			else
				commonSuccessor = succ
			end
		end
		if hasElse then
			table_insert(lines, indentStr .. "else")
			if elseCode ~= "" then
				table_insert(lines, elseCode)
			end
		end
		table_insert(lines, indentStr .. "end")

		if commonSuccessor and not visited[commonSuccessor] then
			local succCode = structureBlock(commonSuccessor, blocks, idom, frontier, backEdges, visited, indent, trackedValues, strings, proto, regNames, decoded, upvalueMapping, ssaVariables, pendingSelfCalls)
			if succCode and succCode ~= "" then
				table_insert(lines, succCode)
			end
		elseif not commonSuccessor then

			for _, thenSucc in ipairs(thenBlock.successors) do
				if thenSucc ~= elseBlock then
					for _, elseSucc in ipairs(elseBlock.successors) do
						if thenSucc == elseSucc and not visited[thenSucc] then
							local succCode = structureBlock(thenSucc, blocks, idom, frontier, backEdges, visited, indent, trackedValues, strings, proto, regNames, decoded, upvalueMapping, ssaVariables, pendingSelfCalls)
							if succCode and succCode ~= "" then
								table_insert(lines, succCode)
							end
							break
						end
					end
				end
			end
		end

		return table_concat(lines, "\n")
	end
	if #block.successors == 1 and not visited[block.successors[1]] then
		local succCode = structureBlock(block.successors[1], blocks, idom, frontier, backEdges, visited, indent, trackedValues, strings, proto, regNames, decoded, upvalueMapping, ssaVariables, pendingSelfCalls)
		if succCode and succCode ~= "" then
			table_insert(lines, succCode)
		elseif succCode == nil then
			table_insert(lines, "-- recursive structureBlock returned nil")
		end
	end
	local result = table_concat(lines, "\n")
	if not result then
		return "-- table_concat returned nil (lines count: " .. tostring(#lines) .. ")"
	end
	return result or ""
end
local function filterTrivialInstructions(blocks)
    for _, block in ipairs(blocks) do
        local newInstructions = {}
        for _, insnData in ipairs(block.instructions) do
            local insn = insnData.insn
            local n = insn.name
            local keep = true
            if n == "NOP" or n == "BREAK" or n == "NATIVECALL" or n == "FASTPCALL" then
                keep = false
            end
            if keep then
                table.insert(newInstructions, insnData)
            end
        end
        block.instructions = newInstructions
    end
    return blocks
end
local function applyPatternMatching(blocks, strings, constants)
    if not strings then
        return blocks
    end
    for _, block in ipairs(blocks) do
        local newInstructions = {}
        local i = 1
        while i <= #block.instructions do
            local insnData = block.instructions[i]
            if not insnData or not insnData.insn then
                i = i + 1
                continue
            end
            local insn = insnData.insn
            local n = insn.name
            if n == "DUPTABLE" then
                local A = insn.A or 0
                local setListCount = 0
                local setTableKSCount = 0
                local j = i + 1
                while j <= #block.instructions do
                    local nextInsn = block.instructions[j].insn
                    if nextInsn.name == "SETLIST" and nextInsn.A == A then
                        setListCount = setListCount + 1
                        j = j + 1
                    elseif nextInsn.name == "SETTABLEKS" and nextInsn.B == A then
                        setTableKSCount = setTableKSCount + 1
                        j = j + 1
                    else
                        break
                    end
                end
                if setListCount > 0 or setTableKSCount > 0 then
                    local values = {}
                    local fields = {}
                    for k = 1, setListCount do
                        local setInsn = block.instructions[i + k].insn
                        local aux = block.instructions[i + k].aux or 0
                        local C = setInsn.C or 0
                        local B = setInsn.B or 0
                        for v = 0, C - 2 do
                            values[#values + 1] = B + v
                        end
                    end
                    for k = 1, setTableKSCount do
                        local setKSInsn = block.instructions[i + setListCount + k]
                        if setKSInsn and setKSInsn.insn then
                            local field = resolveConstString(constants, setKSInsn.aux)
                            local valueReg = setKSInsn.insn.A
                            if field and valueReg then
                                fields[#fields + 1] = {key = field, valueReg = valueReg}
                            end
                        end
                    end
                    local combinedInsn = {
                        insn = {
                            name = "TABLELITERAL",
                            A = A,
                            values = values,
                            fields = fields,
                        },
                        aux = insnData.aux,
                        meta = insnData.meta,
                        pc = insnData.pc,
                        ssaVersions = insnData.ssaVersions,
                        variable = insnData.variable,
                        ssaVersion = insnData.ssaVersion,
                        ssaReg = insnData.ssaReg,
                    }
                    table.insert(newInstructions, combinedInsn)
                    i = i + 1 + setListCount + setTableKSCount
                    continue
                end
                table.insert(newInstructions, insnData)
                i = i + 1
            elseif n == "GETIMPORT" then
                if insnData.consumedByInlining then
                    i = i + 1
                    continue
                end
                local importPath = decodeAux(insn, insnData.aux, strings, constants)
                insnData.importPath = importPath
                table.insert(newInstructions, insnData)
                i = i + 1
            elseif n == "GETTABLEKS" then
                local field = resolveConstString(constants, insnData.aux)
                local chainFields = {field}
                local chainBase = insnData.insn.B
                local j = i + 1
                while j <= #block.instructions do
                    local nextInsnData = block.instructions[j]
                    if nextInsnData and nextInsnData.insn and nextInsnData.insn.name == "GETTABLEKS" then
                        if nextInsnData.insn.B == insnData.insn.A then
                            local nextField = resolveConstString(constants, nextInsnData.aux)
                            if nextField then
                                table.insert(chainFields, nextField)
                                insnData = nextInsnData
                                i = j
                                j = j + 1
                                continue
                            end
                        end
                    end
                    break
                end
                if #chainFields > 1 then
                    local collapsedInsn = {
                        insn = {
                            name = "PROPERTYCHAIN",
                            A = insnData.insn.A,
                            B = chainBase,
                            fields = chainFields,
                        },
                        aux = insnData.aux,
                        meta = insnData.meta,
                        pc = insnData.pc,
                        ssaVersions = insnData.ssaVersions,
                        variable = insnData.variable,
                        ssaVersion = insnData.ssaVersion,
                        ssaReg = insnData.ssaReg,
                    }
                    table.insert(newInstructions, collapsedInsn)
                else
                    table.insert(newInstructions, insnData)
                end
                i = i + 1
            elseif n == "NAMECALL" then
                local A = insn.A or 0
                local B = insn.B or 0
                local methodName = resolveConstString(constants, insnData.aux)
                if not methodName or methodName == "" or not isValidIdentifier(methodName) then
                    table.insert(newInstructions, insnData)
                    i = i + 1
                    continue
                end
                local objType = nil
                if insnData.trackedB and type(insnData.trackedB) == "string" then
                    local tracked = insnData.trackedB
                    if tracked and tracked:match("^[a-zA-Z_][a-zA-Z0-9_]*$") and builtinLibraries[tracked] then
                        objType = tracked
                    end
                end
                if objType and builtinLibraries[objType] then
                    if not libraryHasMethod(objType, methodName) then
                        table.insert(newInstructions, insnData)
                        i = i + 1
                        continue
                    end
                end
                local objSource = B
                local trackedObjValue = insnData.trackedB
                local searchIdx = #newInstructions
                local foundInNew = false
                while searchIdx >= 1 do
                    local prevInsnData = newInstructions[searchIdx]
                    if prevInsnData and prevInsnData.insn then
                        local prevInsn = prevInsnData.insn
                        if prevInsn.name == "GETIMPORT" and prevInsn.A == B then
                            local importPath = prevInsnData.importPath
                            if not importPath then
                                importPath = decodeAux(prevInsn, prevInsnData.aux, strings, proto and proto.constants)
                            end
                            if importPath and importPath ~= "" then
                                trackedObjValue = importPath
                            else
                                trackedObjValue = nil
                            end
                            foundInNew = true
                            break
                        elseif prevInsn.name == "MOVE" and prevInsn.A == B then
                            B = prevInsn.B or B
                            trackedObjValue = prevInsnData.trackedB
                        else
                            break
                        end
                    else
                        break
                    end
                    searchIdx = searchIdx - 1
                end
                if not foundInNew then
                    for originalSearchIdx = i - 1, 1, -1 do
                        local originalInsnData = block.instructions[originalSearchIdx]
                        if originalInsnData and originalInsnData.insn then
                            local originalInsn = originalInsnData.insn
                            if originalInsn.A == B then
                                if originalInsn.name == "GETIMPORT" then
                                    local importPath = originalInsnData.importPath
                                    if not importPath then
                                        importPath = decodeAux(originalInsn, originalInsnData.aux, strings, proto and proto.constants)
                                    end
                                    if importPath and importPath ~= "" then
                                        trackedObjValue = importPath
                                    else
                                        trackedObjValue = nil
                                    end
                                    break
                                elseif originalInsn.name == "MOVE" then
                                    B = originalInsn.B or B
                                else
                                    break
                                end
                            end
                        end
                    end
                end
                if i + 1 <= #block.instructions then
                    local nextInsnData = block.instructions[i + 1]
                    if nextInsnData and nextInsnData.insn then
                        local nextInsn = nextInsnData.insn
                        if nextInsn.name == "CALL" and nextInsn.A == A then
                            local callB = nextInsn.B or 0
                            local callC = nextInsn.C or 0
                            local args = {}
                            local inlineArgs = {}
                            if callB >= 2 then
                                for argIdx = 2, callB - 1 do
                                    local argReg = A + argIdx
                                    args[#args + 1] = argReg
                                    if not Config.conservativeRegisters then
                                        local searchIdx = #newInstructions
                                        while searchIdx >= 1 do
                                            local prevInsnData = newInstructions[searchIdx]
                                            if prevInsnData and prevInsnData.insn then
                                                local prevInsn = prevInsnData.insn
                                                if prevInsn.A == argReg then
                                                    if prevInsn.name == "LOADK" and prevInsnData.constantValue ~= nil then
                                                        inlineArgs[argIdx - 1] = {value = prevInsnData.constantValue, type = prevInsnData.constantType or "string"}
                                                        prevInsnData.consumedByInlining = true
                                                        break
                                                    elseif prevInsn.name == "LOADN" then
                                                        inlineArgs[argIdx - 1] = {value = prevInsn.D, type = "number"}
                                                        prevInsnData.consumedByInlining = true
                                                        break
                                                    elseif prevInsn.name == "LOADB" then
                                                        inlineArgs[argIdx - 1] = {value = (prevInsn.B ~= 0), type = "boolean"}
                                                        prevInsnData.consumedByInlining = true
                                                        break
                                                    elseif prevInsn.name == "MOVE" then
                                                        argReg = prevInsn.B or argReg
                                                    else
                                                        break
                                                    end
                                                end
                                            end
                                            searchIdx = searchIdx - 1
                                        end

                                    end
                                end
                            end
                            local originalObjSource = objSource
                            if not Config.conservativeRegisters then
                                local searchIdx = #newInstructions
                                local found = false
                                while searchIdx >= 1 and not found do
                                    local prevInsnData = newInstructions[searchIdx]
                                    if prevInsnData and prevInsnData.insn then
                                        local prevInsn = prevInsnData.insn
                                        if (prevInsn.name == "GETIMPORT" or prevInsn.name == "LOADK") and prevInsn.A == originalObjSource then
                                            prevInsnData.consumedByInlining = true
                                            found = true
                                        elseif prevInsn.name == "MOVE" and prevInsn.A == originalObjSource then
                                            originalObjSource = prevInsn.B or originalObjSource
                                        else
                                            break
                                        end
                                    end
                                    searchIdx = searchIdx - 1
                                end
                                if not found then
                                    for originalSearchIdx = i - 1, 1, -1 do
                                        local originalInsnData = block.instructions[originalSearchIdx]
                                        if originalInsnData and originalInsnData.insn then
                                            local originalInsn = originalInsnData.insn
                                            if (originalInsn.name == "GETIMPORT" or originalInsn.name == "LOADK") and originalInsn.A == originalObjSource then
                                                originalInsnData.consumedByInlining = true
                                                found = true
                                                break
                                            end
                                        end
                                    end
                                end
                            end
                            local combinedInsn = {
                                insn = {
                                    name = "METHODCALL",
                                    A = A,
                                    B = objSource,
                                    C = callC,
                                    args = args,
                                    methodName = methodName,
                                },
                                aux = insnData.aux,
                                meta = insnData.meta,
                                pc = insnData.pc,
                                trackedB = trackedObjValue,
                                inlineArgs = inlineArgs,
                                ssaVersions = insnData.ssaVersions,
                                variable = insnData.variable,
                                ssaVersion = insnData.ssaVersion,
                                ssaReg = insnData.ssaReg,
                            }

                            if methodName:lower() == "getservice" and #inlineArgs > 0 and inlineArgs[1] and inlineArgs[1].type == "string" then
                                combinedInsn.serviceName = inlineArgs[1].value
                            end

                            if (methodName:lower() == "waitforchild" or methodName:lower() == "findfirstchild") and #inlineArgs > 0 and inlineArgs[1] and inlineArgs[1].type == "string" then
                                combinedInsn.childName = inlineArgs[1].value
                            end

                            table.insert(newInstructions, combinedInsn)
                            i = i + 2
                            continue
                        end
                    end
                end
                table.insert(newInstructions, insnData)
                i = i + 1
            elseif n == "CALL" then
                local A = insn.A or 0
                local B = insn.B or 0
                local C = insn.C or 0
                local inlineArgs = {}
                if not Config.conservativeRegisters and B > 1 then
                    for argIdx = 1, B - 1 do
                        local argReg = A + argIdx
                        local searchIdx = #newInstructions
                        while searchIdx >= 1 do
                            local prevInsnData = newInstructions[searchIdx]
                            if prevInsnData and prevInsnData.insn then
                                local prevInsn = prevInsnData.insn
                                if prevInsn.A == argReg then
                                    if prevInsn.name == "LOADK" and prevInsnData.constantValue ~= nil then
                                        inlineArgs[argIdx] = {value = prevInsnData.constantValue, type = prevInsnData.constantType or "string"}
                                        prevInsnData.consumedByInlining = true
                                        break
                                    elseif prevInsn.name == "LOADN" then
                                        inlineArgs[argIdx] = {value = prevInsn.D, type = "number"}
                                        prevInsnData.consumedByInlining = true
                                        break
                                    elseif prevInsn.name == "LOADB" then
                                        inlineArgs[argIdx] = {value = (prevInsn.B ~= 0), type = "boolean"}
                                        prevInsnData.consumedByInlining = true
                                        break
                                    elseif prevInsn.name == "MOVE" then
                                        argReg = prevInsn.B or argReg
                                    else
                                        break
                                    end
                                end
                            end
                            searchIdx = searchIdx - 1
                        end
                    end
                end
                if next(inlineArgs) ~= nil then
                    insnData.inlineArgs = inlineArgs
                end
                table.insert(newInstructions, insnData)
                i = i + 1
            elseif n == "LOADK" or n == "LOADN" or n == "LOADB" then
                if insnData.consumedByInlining then
                    i = i + 1
                    continue
                end
                local A = insn.A or 0
                local constValue = nil
                local constType = nil
                if n == "LOADK" then
                    local D = insn.D
                    if constants and constants[D + 1] then
                        local const = constants[D + 1]
                        if const.type == "string" then
                            constValue = const.value
                            constType = "string"
                        elseif const.type == "number" then
                            constValue = const.value
                            constType = "number"
                        elseif const.type == "boolean" then
                            constValue = const.value
                            constType = "boolean"
                        end
                    end
                elseif n == "LOADN" then
                    constValue = insn.D
                    constType = "number"
                elseif n == "LOADB" then
                    constValue = (insn.B ~= 0)
                    constType = "boolean"
                end
                if constValue ~= nil then
                    insnData.constantValue = constValue
                    insnData.constantType = constType
                end
                table.insert(newInstructions, insnData)
                i = i + 1
            elseif n == "MOVE" then
                local A = insn.A or 0
                local B = insn.B or 0
                table.insert(newInstructions, insnData)
                i = i + 1
            else
                table.insert(newInstructions, insnData)
                i = i + 1
            end
        end
        block.instructions = newInstructions
    end
    return blocks
end
local function buildSSA(blocks, proto)
    local regDefs = {}
    local regUses = {}
    local regValues = {}
    local constValues = {}
    local regUseCount = {}
    local registerWriteOps = {
        MOVE = true, LOADK = true, LOADKX = true, LOADN = true, LOADB = true, LOADNIL = true,
        ADD = true, SUB = true, MUL = true, DIV = true, MOD = true, POW = true,
        ADDK = true, SUBK = true, MULK = true, DIVK = true, MODK = true, POWK = true,
        AND = true, OR = true, ANDK = true, ORK = true, CONCAT = true,
        NOT = true, MINUS = true, LENGTH = true, IDIV = true, IDIVK = true, SUBRK = true, DIVRK = true,
        GETTABLE = true, GETTABLEKS = true, GETTABLEN = true, GETIMPORT = true,
        GETGLOBAL = true, GETUPVAL = true, GETUDATAKS = true,
        NAMECALL = true, CALL = true, NEWCLOSURE = true, DUPCLOSURE = true,
        NEWTABLE = true, DUPTABLE = true, GETVARARGS = true,
    }
    local function writesRegisterA(opName)
        return registerWriteOps[opName] == true
    end
    local function recordRegisterUse(register, block)
        if type(register) ~= "number" or register < 0 then
            return
        end
        if not regUses[register] then
            regUses[register] = {}
        end
        regUseCount[register] = (regUseCount[register] or 0) + 1
        table.insert(regUses[register], block)
    end
    if proto.constants then
        for i, const in ipairs(proto.constants) do
            constValues[i - 1] = const
        end
    end
    local ssaInstructionCounter = 0
    for _, block in ipairs(blocks) do
        for _, insnData in ipairs(block.instructions) do
            ssaInstructionCounter += 1
            if ssaInstructionCounter % 256 == 0 then cooperativeCheckpoint() end
            local insn = insnData.insn
            local n = insn.name
            local A = insn.A
            local B = insn.B
            local C = insn.C
            local D = insn.D
            if A ~= nil and writesRegisterA(n) then
                if not regDefs[A] then regDefs[A] = {} end
                table.insert(regDefs[A], block)
                if n == "MOVE" and B ~= nil then
                    local movedVal = regValues[B]

                    if movedVal and type(movedVal) == "string" then
                        if movedVal:match("^table:") or movedVal:match("^function:") or movedVal:match("^userdata:") then
                            regValues[A] = nil
                        else
                            regValues[A] = movedVal
                        end
                    else
                        regValues[A] = movedVal
                    end
                elseif n == "LOADK" and D ~= nil then
                    local const = constValues[D]
                    if const and const.type == "string" and const.value then
                        local s = const.value
                        if isValidIdentifier(s) then
                            regValues[A] = s
                        else
                            regValues[A] = nil
                        end
                    elseif const and const.type == "number" then
                        regValues[A] = tostring(const.value)
                    elseif const and const.type == "boolean" then
                        regValues[A] = const.value and "true" or "false"
                    elseif const and (const.type == "table" or const.type == "table+k") then

                        regValues[A] = nil
                    else
                        regValues[A] = nil
                    end
                elseif n == "LOADN" and D ~= nil then

                    regValues[A] = nil
                elseif n == "LOADB" and B ~= nil then

                    regValues[A] = nil
                elseif n == "GETIMPORT" and insnData.importPath then
                    local importPath = insnData.importPath
                    if importPath and (importPath:match("^[%a_][%w_]*$") or importPath:match("^_[%w_]*$")) then
                        regValues[A] = importPath
                    else
                        regValues[A] = nil
                    end
                elseif n == "GETTABLEKS" then
                    regValues[A] = nil
                elseif n == "NAMECALL" then
                    regValues[A] = nil
                elseif n == "CALL" then
                    regValues[A] = nil
                elseif n == "GETTABLE" then
                    regValues[A] = nil
                elseif n == "GETTABLEN" then
                    regValues[A] = nil
                elseif n == "NEWTABLE" then
                    regValues[A] = nil
                elseif n == "DUPTABLE" then
                    regValues[A] = nil
                elseif n == "NEWCLOSURE" then
                    regValues[A] = nil
                elseif n == "DUPCLOSURE" then
                    regValues[A] = nil
                elseif n == "SETGLOBAL" then
                    regValues[A] = nil
                elseif n == "SETUPVAL" then
                    regValues[A] = nil
                elseif n == "SETTABLE" then
                    regValues[A] = nil
                elseif n == "SETTABLEKS" then
                    regValues[A] = nil
                elseif n == "SETTABLEN" then
                    regValues[A] = nil
                else
                    regValues[A] = nil
                end
            end

            if B ~= nil and (n == "MOVE" or n == "ADD" or n == "SUB" or n == "MUL" or n == "DIV" or n == "MOD" or n == "POW" or
                n == "ADDK" or n == "SUBK" or n == "MULK" or n == "DIVK" or n == "MODK" or n == "POWK" or
                n == "AND" or n == "OR" or n == "ANDK" or n == "ORK" or n == "CONCAT" or
                n == "NOT" or n == "MINUS" or n == "LENGTH" or n == "GETTABLE" or n == "SETTABLE" or
                n == "GETTABLEKS" or n == "SETTABLEKS" or n == "GETTABLEN" or n == "SETTABLEN" or
                n == "NAMECALL" or n == "IDIV" or n == "IDIVK" or n == "SUBRK" or n == "DIVRK") then
                recordRegisterUse(B, block)
            end
            if C ~= nil and (n == "ADD" or n == "SUB" or n == "MUL" or n == "DIV" or n == "MOD" or n == "POW" or
                n == "ADDK" or n == "SUBK" or n == "MULK" or n == "DIVK" or n == "MODK" or n == "POWK" or
                n == "AND" or n == "OR" or n == "ANDK" or n == "ORK" or n == "CONCAT" or
                n == "GETTABLE" or n == "SETTABLE" or n == "IDIV" or n == "IDIVK" or n == "SUBRK" or n == "DIVRK") then
                recordRegisterUse(C, block)
            end

            if n == "SETGLOBAL" or n == "SETUPVAL" or n == "SETTABLE" or
                n == "SETTABLEKS" or n == "SETTABLEN" or n == "SETLIST" then
                recordRegisterUse(A, block)
                if n == "SETLIST" then
                    local valueCount = B or 0
                    if valueCount == 0 then
                        valueCount = math.max(0, (proto.maxStackSize or proto.maxStacksize or (A + 1)) - A - 1)
                    end
                    for valueOffset = 1, valueCount do
                        recordRegisterUse(A + valueOffset, block)
                    end
                end
            end

            if n == "JUMPIF" or n == "JUMPIFNOT" or n == "JUMPIFEQ" or
                n == "JUMPIFNOTEQ" or n == "JUMPIFLE" or n == "JUMPIFLT" or
                n == "JUMPIFNOTLE" or n == "JUMPIFNOTLT" or n == "JUMPXEQKNIL" or
                n == "JUMPXEQKB" or n == "JUMPXEQKN" or n == "JUMPXEQKS" then
                recordRegisterUse(A, block)
            end
            if (n == "JUMPIFEQ" or n == "JUMPIFNOTEQ" or n == "JUMPIFLE" or n == "JUMPIFLT" or
                n == "JUMPIFNOTLE" or n == "JUMPIFNOTLT") and insnData.aux ~= nil then
                recordRegisterUse(bit_band(insnData.aux, 0xFF), block)
            end

            if n == "CALL" and A ~= nil then
                recordRegisterUse(A, block)
                local argCount = math.max(0, (B or 1) - 1)
                for argIdx = 1, argCount do
                    recordRegisterUse(A + argIdx, block)
                end
            end

            if n == "RETURN" and A ~= nil then
                local lastReturnRegister
                if (B or 0) == 0 then
                    lastReturnRegister = (proto.maxStackSize or proto.maxStacksize or (A + 1)) - 1
                else
                    lastReturnRegister = A + B - 2
                end
                for resultRegister = A, lastReturnRegister do
                    recordRegisterUse(resultRegister, block)
                end
            end
        end
    end
    local dominators, reachable = computeDominators(blocks)
    local idom = computeImmediateDominators(blocks, dominators, reachable)
    local frontier = computeDominanceFrontier(blocks, idom, reachable)
    local phiNodes = {}
    for reg, defBlocks in pairs(regDefs) do
        if #defBlocks > 1 then
            local worklist = {}
            for _, defBlock in ipairs(defBlocks) do
                table.insert(worklist, defBlock)
            end
            while #worklist > 0 do
                local current = table.remove(worklist)
                for dfBlock, _ in pairs(frontier[current]) do
                    if not phiNodes[dfBlock] then phiNodes[dfBlock] = {} end
                    if not phiNodes[dfBlock][reg] then
                        phiNodes[dfBlock][reg] = true
                        table.insert(worklist, dfBlock)
                    end
                end
            end
        end
    end
    local regVersions = {}
    local regNames = {}
    local ssaVariables = {}
    if proto.locals then
        for _, localInfo in ipairs(proto.locals) do
            if localInfo.name then
                regNames[localInfo.register] = localInfo.name
            end
        end
    end
    local currentSSAVersions = {}
    for _, block in ipairs(blocks) do
        if phiNodes[block] then
            for reg, _ in pairs(phiNodes[block]) do
                if not block.phiNodes then block.phiNodes = {} end
                block.phiNodes[reg] = true
                currentSSAVersions[reg] = (currentSSAVersions[reg] or 0) + 1
            end
        end
        for _, insnData in ipairs(block.instructions) do
            local insn = insnData.insn
            local n = insn.name
            local A = insn.A
            local B = insn.B
            local C = insn.C

            insnData.ssaVersions = {}
            if A ~= nil and (not writesRegisterA(n) or n == "CALL") then
                insnData.ssaVersions[A] = currentSSAVersions[A] or 1
            end
            if B ~= nil then
                insnData.ssaVersions[B] = currentSSAVersions[B] or 1
            end
            if C ~= nil then
                insnData.ssaVersions[C] = currentSSAVersions[C] or 1
            end
            if (n == "JUMPIFEQ" or n == "JUMPIFNOTEQ" or n == "JUMPIFLE" or n == "JUMPIFLT" or
                n == "JUMPIFNOTLE" or n == "JUMPIFNOTLT") and insnData.aux ~= nil then
                local auxRegister = bit_band(insnData.aux, 0xFF)
                insnData.ssaVersions[auxRegister] = currentSSAVersions[auxRegister] or 1
            end
            if n == "CALL" and A ~= nil then
                for argIndex = 1, math.max(0, (B or 1) - 1) do
                    local argRegister = A + argIndex
                    insnData.ssaVersions[argRegister] = currentSSAVersions[argRegister] or 1
                end
            elseif n == "RETURN" and A ~= nil then
                local lastReturnRegister
                if (B or 0) == 0 then
                    lastReturnRegister = (proto.maxStackSize or proto.maxStacksize or (A + 1)) - 1
                else
                    lastReturnRegister = A + B - 2
                end
                for returnRegister = A, lastReturnRegister do
                    insnData.ssaVersions[returnRegister] = currentSSAVersions[returnRegister] or 1
                end
            elseif n == "SETLIST" and A ~= nil then
                local valueCount = B or 0
                if valueCount == 0 then
                    valueCount = math.max(0, (proto.maxStackSize or proto.maxStacksize or (A + 1)) - A - 1)
                end
                for valueOffset = 1, valueCount do
                    local valueRegister = A + valueOffset
                    insnData.ssaVersions[valueRegister] = currentSSAVersions[valueRegister] or 1
                end
            end

            if A ~= nil and writesRegisterA(n) then
                regVersions[A] = (regVersions[A] or 0) + 1
                local ssaVersion = regVersions[A]
                currentSSAVersions[A] = ssaVersion
                insnData.ssaVersion = ssaVersion
                insnData.ssaReg = A
                insnData.debugName = regNames[A]
                local varKey = A .. "_" .. ssaVersion
                if not ssaVariables[varKey] then
                    local baseName = regNames[A] or ("r" .. tostring(A))
                    local varName = baseName

                    ssaVariables[varKey] = Variable.new(varName)
                    ssaVariables[varKey].register = A
                    ssaVariables[varKey].ssaVersion = ssaVersion
                    ssaVariables[varKey].useCount = 0
                end
                insnData.variable = ssaVariables[varKey]

                local trackedVal = regValues[A]
                if trackedVal and type(trackedVal) == "string" then
                    if trackedVal:match("^table:") or trackedVal:match("^function:") or trackedVal:match("^userdata:") then
                        insnData.trackedValue = nil
                    else
                        insnData.trackedValue = trackedVal
                    end
                else
                    insnData.trackedValue = trackedVal
                end
                insnData.useCount = regUseCount[A]
            end
            if insn.B ~= nil then
                local trackedB = regValues[insn.B]
                if trackedB and type(trackedB) == "string" then
                    if trackedB:match("^table:") or trackedB:match("^function:") or trackedB:match("^userdata:") then
                        insnData.trackedB = nil
                    else
                        insnData.trackedB = trackedB
                    end
                else
                    insnData.trackedB = trackedB
                end
            end
            if insn.C ~= nil then
                local trackedC = regValues[insn.C]
                if trackedC and type(trackedC) == "string" then
                    if trackedC:match("^table:") or trackedC:match("^function:") or trackedC:match("^userdata:") then
                        insnData.trackedC = nil
                    else
                        insnData.trackedC = trackedC
                    end
                else
                    insnData.trackedC = trackedC
                end
            end
        end
    end
    return blocks, phiNodes, ssaVariables
end
local function ssaDeadCodeElimination(blocks, phiNodes)
    for _, block in ipairs(blocks) do
        local newInstructions = {}
        for _, insnData in ipairs(block.instructions) do
            local insn = insnData.insn
            local n = insn.name
            if n ~= "NOP" and n ~= "BREAK" then
                table.insert(newInstructions, insnData)
            end
        end
        block.instructions = newInstructions
    end
    return blocks
end
local function ssaCopyPropagation(blocks)
    for _, block in ipairs(blocks) do
        for _, insnData in ipairs(block.instructions) do
            local insn = insnData.insn
            if insn.name == "MOVE" and insnData.trackedB then
                local tracked = insnData.trackedB
                if tracked and (tracked == "true" or tracked == "false" or tracked == "nil" or tracked:match("^-?%d+%.?%d*$")) then
                    insnData.foldedConstant = tracked
                end
            end
        end
    end
    return blocks
end
local function eliminateDeadCode(blocks, ssaVariables, regUseCount)
    for _, block in ipairs(blocks) do
        local instructions = block.instructions
        local newInstructions = {}

        local usedDefs = {}
        for _, insnData in ipairs(instructions) do
            local insn = insnData.insn
            local n = insn.name

            if insn.B ~= nil and (n == "MOVE" or n == "ADD" or n == "SUB" or n == "MUL" or n == "DIV" or n == "MOD" or n == "POW" or
                n == "ADDK" or n == "SUBK" or n == "MULK" or n == "DIVK" or n == "MODK" or n == "POWK" or
                n == "AND" or n == "OR" or n == "ANDK" or n == "ORK" or n == "CONCAT" or
                n == "NOT" or n == "MINUS" or n == "LENGTH" or n == "GETTABLE" or n == "SETTABLE" or
                n == "GETTABLEKS" or n == "SETTABLEKS" or n == "GETTABLEN" or n == "SETTABLEN" or
                n == "SETGLOBAL" or n == "SETUPVAL" or n == "NAMECALL" or n == "CALL" or n == "RETURN" or
                n == "JUMPIF" or n == "JUMPIFNOT" or n == "JUMPIFEQ" or n == "JUMPIFNOTEQ" or n == "JUMPIFLE" or n == "JUMPIFLT" or n == "JUMPIFNOTLE" or n == "JUMPIFNOTLT" or
                n == "IDIV" or n == "IDIVK" or n == "SUBRK" or n == "DIVRK") then
                if insnData.ssaReg and insnData.ssaVersion then
                    local sourceKey = insn.B .. "_" .. (insnData.ssaVersions and insnData.ssaVersions[insn.B] or 1)
                    usedDefs[sourceKey] = true
                end
            end

            if insn.C ~= nil and (n == "ADD" or n == "SUB" or n == "MUL" or n == "DIV" or n == "MOD" or n == "POW" or
                n == "ADDK" or n == "SUBK" or n == "MULK" or n == "DIVK" or n == "MODK" or n == "POWK" or
                n == "AND" or n == "OR" or n == "ANDK" or n == "ORK" or n == "CONCAT" or
                n == "GETTABLE" or n == "SETTABLE" or n == "IDIV" or n == "IDIVK" or n == "SUBRK" or n == "DIVRK") then
                local sourceKey = insn.C .. "_" .. (insnData.ssaVersions and insnData.ssaVersions[insn.C] or 1)
                usedDefs[sourceKey] = true
            end
        end

        for _, insnData in ipairs(instructions) do
            local insn = insnData.insn
            local n = insn.name
            local keep = true

            if n == "CALL" or n == "NAMECALL" or n == "SETGLOBAL" or n == "SETUPVAL" or
               n == "SETTABLE" or n == "SETTABLEKS" or n == "SETTABLEN" or
               n == "RETURN" or n == "CLOSEUPVALS" or n == "FORGLOOP" or n == "FORNLOOP" then
                keep = true
            elseif insnData.ssaReg and insnData.ssaVersion then
                local varKey = insnData.ssaReg .. "_" .. insnData.ssaVersion

                if not usedDefs[varKey] then

                    if n == "MOVE" then
                        local sourceKey = insn.B .. "_" .. (insnData.ssaVersions and insnData.ssaVersions[insn.B] or 1)
                        if not usedDefs[sourceKey] then
                            keep = false
                        end
                    else
                        keep = false
                    end
                end
            end

            if keep then
                table.insert(newInstructions, insnData)
            end
        end

        block.instructions = newInstructions
    end
    return blocks
end
local function simplifyBooleanTernaries(blocks)
    for _, block in ipairs(blocks) do
        local instructions = block.instructions
        for i = 1, #instructions - 2 do
            local insn1 = instructions[i].insn
            local insn2 = instructions[i + 1].insn
            local insn3 = instructions[i + 2].insn
            if insn1.name == "JUMPIFNOT" and insn2.name == "LOADB" and insn3.name == "LOADB" then
                if insn1.A == insn2.A and insn2.A == insn3.A and insn2.B == 1 and insn3.B == 0 then
                    instructions[i + 1].skip = true
                    instructions[i + 2].skip = true
                end
            end
        end
        local newInstructions = {}
        for _, insnData in ipairs(instructions) do
            if not insnData.skip then
                table.insert(newInstructions, insnData)
            end
        end
        block.instructions = newInstructions
    end
    return blocks
end
local function simplifyAndChains(blocks)
    for _, block in ipairs(blocks) do
        local instructions = block.instructions
        for i = 1, #instructions - 3 do
            local insn1 = instructions[i].insn
            local insn2 = instructions[i + 1].insn
            local insn3 = instructions[i + 2].insn
            if (insn1.name == "LOADK" or insn1.name == "LOADN") and insn2.name == "JUMPIFNOT" and
               (insn3.name == "LOADK" or insn3.name == "LOADN") and insn1.A == insn2.A then
                if insn2.D and insn2.D > 0 and insn2.D < 10 then
                    instructions[i + 2].andChain = true
                    instructions[i + 2].andChainSource = insn1.A
                end
            end
        end
    end
    return blocks
end
local function collapseMultiReturns(blocks)
    for _, block in ipairs(blocks) do
        local instructions = block.instructions
        for i = 1, #instructions - 1 do
            local insn1 = instructions[i].insn
            local insn2 = instructions[i + 1].insn
            if insn1.name == "CALL" and insn1.C > 1 and insn2.name == "MOVE" then
                if insn2.B >= insn1.A and insn2.B < insn1.A + insn1.C - 1 then
                    insn2.collapseSource = i
                end
            end
        end
    end
    return blocks
end
local function utilizeDebugInfo(blocks, proto)
    if not proto or not proto.locals then
        return blocks
    end

    for _, block in ipairs(blocks) do
        for _, insnData in ipairs(block.instructions) do
            local insn = insnData.insn
            local A = insn.A

            if A ~= nil then

                for _, localInfo in ipairs(proto.locals) do
                    if localInfo.register == A and localInfo.name and
                       insnData.pc >= localInfo.startPc and insnData.pc <= localInfo.endPc then
                        insnData.debugName = localInfo.name
                        insnData.hasDebugInfo = true
                    end
                end
            end
        end
    end

    if proto.lineinfo then
        for _, block in ipairs(blocks) do
            for _, insnData in ipairs(block.instructions) do
                local pc = insnData.pc
                if proto.lineinfo[pc] then
                    insnData.debugLine = proto.lineinfo[pc]
                end
            end
        end
    end

    return blocks
end
local function improveLoopPatterns(blocks)
    for _, block in ipairs(blocks) do
        local instructions = block.instructions

        for i = 1, #instructions do
            local insnData = instructions[i]
            local insn = insnData.insn
            local n = insn.name

            if n == "FORNPREP" then
                local nextInsn = instructions[i + 1]
                if nextInsn and nextInsn.insn.name == "FORNLOOP" then
                    insnData.loopType = "numeric_for"
                    insnData.stepReg = insn.A + 2
                end
            end

            if n == "FORGPREP" or n == "FORGPREP_INEXT" or n == "FORGPREP_NEXT" then
                local nextInsn = instructions[i + 1]
                if nextInsn and nextInsn.insn.name == "FORGLOOP" then
                    local aux = nextInsn.insn.aux or 0
                    local ipairsFlag = bit_rshift(aux, 31)
                    if ipairsFlag == 1 then
                        insnData.loopType = "ipairs"
                    else
                        insnData.loopType = "pairs"
                    end
                end
            end

            if n == "JUMPIF" or n == "JUMPIFNOT" then
                local target = insn.D
                if target and target < 0 then
                    insnData.loopCondition = true
                end
            end
        end
    end
    return blocks
end
local function enhanceTypeInference(blocks, proto, constants)
    local regTypes = {}

    for _, block in ipairs(blocks) do
        for _, insnData in ipairs(block.instructions) do
            local insn = insnData.insn
            local n = insn.name
            local A = insn.A

            if A ~= nil then
                if n == "LOADK" then
                    local const = constants and constants[insn.D + 1]
                    if const then
                        if const.type == "string" then
                            regTypes[A] = "string"
                        elseif const.type == "number" then
                            regTypes[A] = "number"
                        elseif const.type == "boolean" then
                            regTypes[A] = "boolean"
                        elseif const.type == "nil" then
                            regTypes[A] = "nil"
                        end
                    end
                elseif n == "LOADN" then
                    regTypes[A] = "number"
                elseif n == "LOADB" then
                    regTypes[A] = "boolean"
                elseif n == "LOADNIL" then
                    regTypes[A] = "nil"
                elseif n == "NEWTABLE" or n == "DUPTABLE" then
                    regTypes[A] = "table"
                elseif n == "NEWCLOSURE" or n == "DUPCLOSURE" then
                    regTypes[A] = "function"
                elseif n == "GETIMPORT" then
                    local const = constants and constants[insn.D + 1]
                    if const and const.type == "import" then

                        local path = const.value
                        if path then
                            if path:match("math%.") then
                                regTypes[A] = "math_lib"
                            elseif path:match("string%.") then
                                regTypes[A] = "string_lib"
                            elseif path:match("table%.") then
                                regTypes[A] = "table_lib"
                            elseif path:match("Instance") then
                                regTypes[A] = "Instance"
                            end
                        end
                    end
                elseif n == "MOVE" then
                    regTypes[A] = regTypes[insn.B]
                elseif n == "GETTABLEKS" or n == "GETTABLEN" then
                    regTypes[A] = "unknown"
                elseif n == "NAMECALL" then
                    regTypes[A] = "unknown"
                elseif n == "CALL" then
                    regTypes[A] = "unknown"
                end
            end

            if A ~= nil and regTypes[A] then
                insnData.inferredType = regTypes[A]
            end
        end
    end

    return blocks
end
local function detectCompilerOptimizations(blocks)
    for _, block in ipairs(blocks) do
        local instructions = block.instructions

        for i = 1, #instructions - 1 do
            local insn1 = instructions[i].insn
            local insn2 = instructions[i + 1].insn

            if insn1.name == "LOADK" and (insn2.name == "ADDK" or insn2.name == "SUBK" or insn2.name == "MULK") then
                instructions[i].constantFolded = true
                instructions[i + 1].constantFoldedSource = i
            end

            if insn1.name == "LOADK" and insn2.name == "LOADK" then
                if insn1.A + 1 == insn2.A then
                    instructions[i].arrayInit = true
                    instructions[i + 1].arrayInit = true
                end
            end
        end

        for i = 1, #instructions do
            local insnData = instructions[i]
            local insn = insnData.insn

            if insn.name == "LOADK" or insn.name == "LOADN" or insn.name == "GETIMPORT" then
                insnData.loopInvariant = true
            end
        end
    end
    return blocks
end
local function detectSwitchStatements(blocks)
    for _, block in ipairs(blocks) do
        local instructions = block.instructions

        local jumpTargets = {}
        local switchReg = nil

        for i, insnData in ipairs(instructions) do
            local insn = insnData.insn
            local n = insn.name

            if n == "JUMPIFEQ" or n == "JUMPIFNOTEQ" then
                if not switchReg then
                    switchReg = insn.A
                elseif insn.A == switchReg then
                    jumpTargets[#jumpTargets + 1] = {
                        insn = insn,
                        insnData = insnData,
                        index = i,
                        target = insn.D
                    }
                end
            elseif n == "JUMP" or n == "JUMPBACK" then

                if #jumpTargets > 0 then
                    jumpTargets[#jumpTargets + 1] = {
                        insn = insn,
                        insnData = insnData,
                        index = i,
                        target = insn.D,
                        isDefault = true
                    }
                end
            end
        end

        if #jumpTargets >= 2 then
            for _, jt in ipairs(jumpTargets) do
                jt.insnData.isSwitchCase = true
                jt.insnData.switchReg = switchReg
            end
        end
    end
    return blocks
end
local function simplifyNestedIfConditions(blocks)
    for _, block in ipairs(blocks) do
        local instructions = block.instructions
        for i = 1, #instructions - 2 do
            local insn1 = instructions[i].insn
            local insn2 = instructions[i + 1].insn
            local insn3 = instructions[i + 2].insn

            if insn1.name == "JUMPIFNOT" and insn2.name == "JUMPIFNOTEQKS" then
                if insn1.A == insn2.A then

                    instructions[i + 1].skip = true
                end
            end
        end
        local newInstructions = {}
        for _, insnData in ipairs(instructions) do
            if not insnData.skip then
                table.insert(newInstructions, insnData)
            end
        end
        block.instructions = newInstructions
    end
    return blocks
end
local function detectConcatChains(blocks)
    for _, block in ipairs(blocks) do
        local instructions = block.instructions
        for i = 1, #instructions - 2 do
            local insn1 = instructions[i].insn
            local insn2 = instructions[i + 1].insn
            local insn3 = instructions[i + 2].insn

            if insn1.name == "CONCAT" and insn2.name == "CONCAT" then
                if insn1.A == insn2.A and insn2.B == insn1.A then
                    instructions[i].concatChain = true
                    instructions[i].concatTarget = insn3 and insn3.C or insn2.C
                end
            end
        end
    end
    return blocks
end
local function simplifyFunctionAssignments(blocks)
    for _, block in ipairs(blocks) do
        local instructions = block.instructions
        for i = 1, #instructions - 2 do
            local insn1 = instructions[i].insn
            local insn2 = instructions[i + 1].insn
            local insn3 = instructions[i + 2].insn

            if (insn1.name == "NEWCLOSURE" or insn1.name == "DUPCLOSURE") and
               insn2.name == "MOVE" and insn2.A == insn1.A and
               insn3.name == "SETTABLEKS" then
                instructions[i + 1].skip = true
                instructions[i].directTableAssign = {
                    tableReg = insn3.B,
                    field = instructions[i + 2].aux,
                    targetReg = insn1.A
                }
                instructions[i + 2].skip = true
            end
        end

        for i = 1, #instructions - 1 do
            local insn1 = instructions[i].insn
            local insn2 = instructions[i + 1].insn

            if (insn1.name == "GETGLOBAL" or insn1.name == "GETIMPORT") and insn2.name == "CALL" then
                if insn1.A == insn2.A then
                    instructions[i].inlineCall = true
                    instructions[i].callInsn = insn2

                    if insn1.name == "GETIMPORT" and instructions[i].importPath then
                        instructions[i + 1].inlinedImportPath = instructions[i].importPath
                    elseif insn1.name == "GETGLOBAL" then
                        local s = resolveConstString(proto and proto.constants, insn1.aux)
                        if s then
                            instructions[i + 1].inlinedImportPath = formatGlobalRef(s)
                        end
                    end
                end
            end

            if (insn1.name == "GETIMPORT") and insn2.name == "NAMECALL" then
                if insn1.A == insn2.B then
                    instructions[i].inlineMethodCall = true
                    instructions[i].methodCallInsn = insn2

                    if instructions[i].importPath then
                        instructions[i + 1].inlinedImportPath = instructions[i].importPath
                    end
                end
            end
        end

        local newInstructions = {}
        for _, insnData in ipairs(instructions) do
            if not insnData.skip then
                if insnData.inlineCall then
                else
                    table.insert(newInstructions, insnData)
                end
            end
        end
        block.instructions = newInstructions
    end
    return blocks
end
local function removeEmptyIfBodies(blocks)
    for _, block in ipairs(blocks) do
        local instructions = block.instructions
        local newInstructions = {}

        for i, insnData in ipairs(instructions) do
            local insn = insnData.insn
            local skip = false

            if insn.name:sub(1, 6) == "JUMPIF" or insn.name:sub(1, 6) == "JUMPX" then

                local targetPc = insnData.targetPc
                if targetPc then

                    local targetBlock = nil
                    for _, b in ipairs(blocks) do
                        if b.startPc == targetPc then
                            targetBlock = b
                            break
                        end
                    end
                    if targetBlock and #targetBlock.instructions == 0 then

                        skip = true
                    end
                end
            end

            if not skip then
                table.insert(newInstructions, insnData)
            end
        end
        block.instructions = newInstructions
    end
    return blocks
end
local function removeRedundantLocals(blocks)
    for _, block in ipairs(blocks) do
        local instructions = block.instructions
        local newInstructions = {}

        for i, insnData in ipairs(instructions) do
            local insn = insnData.insn
            local skip = false

            if insn.name == "MOVE" and insn.A == insn.B then
                skip = true
            elseif insn.name == "MOVE" and insnData.useCount == 0 then
                skip = true
            end

            if not skip then
                table.insert(newInstructions, insnData)
            end
        end
        block.instructions = newInstructions
    end

    for _, block in ipairs(blocks) do
        local instructions = block.instructions
        local newInstructions = {}

        for i, insnData in ipairs(instructions) do
            local insn = insnData.insn
            local skip = false

            if i < #instructions then
                local nextInsnData = instructions[i + 1]
                if nextInsnData and not nextInsnData.skip then
                    local nextInsn = nextInsnData.insn
                    if insn.A ~= nil and nextInsn.A == insn.A then
                        if insnData.useCount == 0 or (insnData.useCount == 1 and i == #instructions - 1) then
                            skip = true
                        elseif (insn.name == "GETIMPORT" or insn.name == "GETUPVAL") and
                               (nextInsn.name == "CALL" or nextInsn.name == "NAMECALL" or nextInsn.name == "METHODCALL") then
                            if insnData.useCount == 1 then
                                skip = true
                            end
                        end
                    end
                end
            end

            if not skip then
                table.insert(newInstructions, insnData)
            end
        end
        block.instructions = newInstructions
    end

    for _, block in ipairs(blocks) do
        local instructions = block.instructions
        local newInstructions = {}

        for i, insnData in ipairs(instructions) do
            local insn = insnData.insn
            local skip = false

            if i < #instructions then
                local nextInsnData = instructions[i + 1]
                if nextInsnData and not nextInsnData.skip then
                    local nextInsn = nextInsnData.insn
                    if insn.A ~= nil and nextInsn.A == insn.A then
                        if insnData.useCount == 0 or (insnData.useCount == 1 and i == #instructions - 1) then
                            skip = true
                        elseif (insn.name == "GETIMPORT" or insn.name == "GETUPVAL") and
                               (nextInsn.name == "CALL" or nextInsn.name == "NAMECALL" or nextInsn.name == "METHODCALL") then
                            if insnData.useCount == 1 then
                                skip = true
                            end
                        end
                    end
                end
            end

            if not skip then
                table.insert(newInstructions, insnData)
            end
        end
        block.instructions = newInstructions
    end

    for _, block in ipairs(blocks) do
        local instructions = block.instructions
        local newInstructions = {}
        local regToIdx = {}

        for i, insnData in ipairs(instructions) do
            local insn = insnData.insn
            local skip = false

            if insn.A ~= nil then
                if regToIdx[insn.A] then
                    local prevIdx = regToIdx[insn.A]
                    local prevInsnData = instructions[prevIdx]
                    if prevInsnData and not prevInsnData.skip then
                        local prevInsn = prevInsnData.insn
                        if (prevInsn.name == "GETIMPORT" or prevInsn.name == "GETUPVAL") and
                           (insn.name == "CALL" or insn.name == "NAMECALL" or insn.name == "METHODCALL") then
                            if prevInsnData.useCount == 1 then
                                skip = true
                            end
                        elseif prevInsn.name == "GETIMPORT" and insn.name == "GETIMPORT" then
                            if prevInsnData.useCount == 0 then
                                skip = true
                            end
                        end
                    end
                end
                regToIdx[insn.A] = i
            end

            if not skip then
                table.insert(newInstructions, insnData)
            end
        end
        block.instructions = newInstructions
    end

    for _, block in ipairs(blocks) do
        local instructions = block.instructions
        local newInstructions = {}

        for i, insnData in ipairs(instructions) do
            local insn = insnData.insn
            local skip = false

            if insn.name == "MOVE" then
                if insnData.useCount == 0 then
                    skip = true
                elseif i < #instructions then
                    local nextInsnData = instructions[i + 1]
                    if nextInsnData and not nextInsnData.skip then
                        local nextInsn = nextInsnData.insn
                        if nextInsn.A == insn.A then
                            skip = true
                        end
                    end
                end
            elseif insn.name == "GETIMPORT" or insn.name == "GETUPVAL" then
                if i < #instructions then
                    local nextInsnData = instructions[i + 1]
                    if nextInsnData and not nextInsnData.skip then
                        local nextInsn = nextInsnData.insn
                        if nextInsn.A == insn.A and (nextInsn.name == "CALL" or nextInsn.name == "NAMECALL" or nextInsn.name == "METHODCALL") then
                            if insn.name == "GETIMPORT" and insnData.importPath then
                                nextInsnData.inlinedImportPath = insnData.importPath
                            end
                            skip = true
                        end
                    end
                end
            elseif insn.name == "LOADK" then
                if i < #instructions then
                    local nextInsnData = instructions[i + 1]
                    if nextInsnData and not nextInsnData.skip then
                        local nextInsn = nextInsnData.insn
                        if nextInsn.A == insn.A and (nextInsn.name == "CALL" or nextInsn.name == "NAMECALL" or nextInsn.name == "METHODCALL") then
                            skip = true
                        end
                    end
                end
            end

            if not skip then
                table.insert(newInstructions, insnData)
            end
        end
        block.instructions = newInstructions
    end
    return blocks
end
decompileProtoBody = function(proto, decoded, indent, upvalueMapping)
    if not proto then
        return "-- proto is nil"
    end
    local ok, blocks = pcall(buildCFGFromProto, proto)
    if not ok then
        return "-- Failed to build CFG: " .. tostring(blocks)
    end
    if not blocks then
        return "-- buildCFGFromProto returned nil"
    end
    if #blocks == 0 then
        return "-- buildCFGFromProto returned 0 blocks"
    end
    if not Config.conservativeRegisters then
        blocks = filterTrivialInstructions(blocks)
    end
    local phiNodes = {}
    local ssaVariables = nil
    if not Config.conservativeRegisters then
        local buildOk
        buildOk, blocks, phiNodes, ssaVariables = pcall(buildSSA, blocks, proto)
        if not buildOk then
            return "-- Failed to build SSA: " .. tostring(blocks)
        end
        if not blocks then
            return "-- buildSSA returned nil"
        end
    end
    local ssaTrackedValues = {}
    if not Config.conservativeRegisters then
        for _, block in ipairs(blocks) do
            for _, insnData in ipairs(block.instructions) do
                if insnData.trackedValue then
                    ssaTrackedValues[insnData.ssaReg or insnData.insn.A] = insnData.trackedValue
                end
            end
        end
        blocks = applyPatternMatching(blocks, decoded.strings, proto.constants)
        blocks = utilizeDebugInfo(blocks, proto)
        blocks = enhanceTypeInference(blocks, proto, proto.constants)

        for _, block in ipairs(blocks) do
            for _, insnData in ipairs(block.instructions) do
                if insnData.insn.name == "METHODCALL" then
                    if insnData.serviceName and isValidIdentifier(insnData.serviceName) then
                        local ssaReg = insnData.ssaReg or insnData.insn.A
                        ssaTrackedValues[ssaReg] = insnData.serviceName
                    elseif insnData.childName and isValidIdentifier(insnData.childName) then
                        local ssaReg = insnData.ssaReg or insnData.insn.A
                        ssaTrackedValues[ssaReg] = insnData.childName
                    end
                end
            end
        end
        blocks = ssaCopyPropagation(blocks)
        blocks = ssaDeadCodeElimination(blocks, phiNodes)
        blocks = simplifyBooleanTernaries(blocks)
        blocks = simplifyAndChains(blocks)
        blocks = improveLoopPatterns(blocks)
        blocks = detectCompilerOptimizations(blocks)
        blocks = detectSwitchStatements(blocks)
        blocks = detectConcatChains(blocks)
        blocks = simplifyNestedIfConditions(blocks)
        blocks = simplifyFunctionAssignments(blocks)
        blocks = removeEmptyIfBodies(blocks)
        blocks = removeRedundantLocals(blocks)
        blocks = collapseMultiReturns(blocks)
    end
    local dominators, reachable = computeDominators(blocks)
    if proto then
        proto.cfgWarnings = proto.cfgWarnings or {}
        for _, analyzedBlock in ipairs(blocks) do
            if analyzedBlock.dominatorWarning then
                table_insert(proto.cfgWarnings, analyzedBlock.dominatorWarning)
            end
        end
    end
    cooperativeCheckpoint()
    local idom = computeImmediateDominators(blocks, dominators, reachable)
    cooperativeCheckpoint()
    local frontier = computeDominanceFrontier(blocks, idom, reachable)
    local backEdges = findBackEdges(blocks, dominators, reachable)
    local visited = {}
    local regValues = {}
    local regNames = {}
    regNames._usedNames = {}
    local registerCount = getRegisterCount(proto, blocks)
    proto._veloxRegisterCount = registerCount
    local parameterNames = getStableParameterNames(proto)
    for registerIndex = 0, registerCount - 1 do
        local preferredName = parameterNames[registerIndex + 1]
            or getUniqueDebugNameForRegister(proto, registerIndex)
            or ("r" .. tostring(registerIndex))
        local stableName = preferredName
        if regNames._usedNames[stableName] then

            stableName = "r" .. tostring(registerIndex)
            local suffix = 1
            while regNames._usedNames[stableName] do
                suffix = suffix + 1
                stableName = "r" .. tostring(registerIndex) .. "_" .. tostring(suffix)
            end
        end
        regNames[registerIndex] = stableName
        regNames._usedNames[stableName] = true
    end

    for _, block in ipairs(blocks) do
        for _, insnData in ipairs(block.instructions) do
            local insn = insnData.insn
            if insn.A ~= nil then
                regNames._usedNames["r" .. tostring(insn.A)] = true
            end
            if insn.B ~= nil then
                regNames._usedNames["r" .. tostring(insn.B)] = true
            end
            if insn.C ~= nil then
                regNames._usedNames["r" .. tostring(insn.C)] = true
            end
        end
    end
    if not Config.conservativeRegisters then
        for i = 0, (proto.parameterCount or 1) - 1 do
            regValues[i] = true
            if not regNames[i] then
                regNames[i] = getDebugNameForReg(proto, i, 0) or ("p" .. tostring(i + 1))
            end
            regNames._usedNames[regNames[i]] = true
        end
    end

    local ssaDeclarations = {}
    if not Config.conservativeRegisters and ssaVariables then
        for varKey, var in pairs(ssaVariables) do
            if var.name and var.name:match("^r%d+_%d+$") then
                if not regValues[var.name] then
                    regValues[var.name] = true
                    regNames._usedNames[var.name] = true
                    table.insert(ssaDeclarations, var.name)
                end
            end
        end
    end

    if not Config.conservativeRegisters and proto.parameterCount == 0 then
        for i = 0, 255 do
            if not regNames[i] then
                regNames[i] = "r" .. tostring(i)
                regNames._usedNames[regNames[i]] = true
            end
        end
    end
    if not blocks[1] then
        return "-- blocks[1] is nil"
    end
    local pendingSelfCalls = {}
    local ok3, result = pcall(structureBlock,
        blocks[1],
        blocks,
        idom,
        frontier,
        backEdges,
        visited,
        indent,
        ssaTrackedValues,
        decoded.strings,
        proto,
        regNames,
        decoded,
        upvalueMapping,
        ssaVariables,
        pendingSelfCalls
    )
    if not ok3 then
        return "-- Failed to structure block: " .. tostring(result)
    end
    if not result then
        return "-- structureBlock returned nil"
    end
    if result == "" then
        return "-- structureBlock returned empty string"
    end

    if Config.conservativeRegisters then
        local declarations = {}
        local parameterCount = tonumber(proto.parameterCount) or 0
        for registerIndex = parameterCount, registerCount - 1 do
            declarations[#declarations + 1] = regNames[registerIndex]
        end
        if #declarations > 0 then
            local indentStr = string_rep("  ", indent)
            result = indentStr .. "local " .. table_concat(declarations, ", ") .. "\n" .. result
        end
    end

    if not Config.conservativeRegisters and #ssaDeclarations > 0 then
        local indentStr = string_rep("  ", indent)
        local declLines = {}
        for _, varName in ipairs(ssaDeclarations) do
            table.insert(declLines, indentStr .. "local " .. varName .. " = nil -- SSA variable")
        end
        result = table_concat(declLines, "\n") .. "\n" .. result
    end

    result = result:gsub("table: 0x%x+", "nil --[[table reference removed]]")

    local diagnosticLines = {}
    for _, warning in ipairs(proto.parseWarnings or {}) do
        warning = tostring(warning):gsub("[\r\n]+", " ")
        table_insert(diagnosticLines, "-- VELOX_DIAGNOSTIC: parser: " .. warning)
    end
    for _, warning in ipairs(proto.cfgWarnings or {}) do
        warning = tostring(warning):gsub("[\r\n]+", " ")
        table_insert(diagnosticLines, "-- VELOX_DIAGNOSTIC: CFG: " .. warning)
    end
    if #diagnosticLines > 0 then
        result = table_concat(diagnosticLines, "\n") .. "\n" .. result
    end
    return result
end
local function generateDisassemblyText(decoded)
    if not decoded or not decoded.protos then
        return "-- No disassembly available"
    end

    for _, proto in ipairs(decoded.protos) do
        local cfgOk, cfgResult = pcall(buildCFGFromProto, proto)
        if not cfgOk then
            proto.cfgWarnings = proto.cfgWarnings or {}
            table_insert(proto.cfgWarnings, "CFG diagnostics failed: " .. tostring(cfgResult))
        end
    end

    local lines = {}
    table.insert(lines, "-- Full Disassembly")
    table.insert(lines, "--")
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

local function generatePrototypeReport(decoded)
    if not decoded or type(decoded.protos) ~= "table" then
        return "-- Prototype inspection unavailable."
    end

    local lines = {
        "-- Function / Prototype Inspector",
        string_format("-- Bytecode version: %s | Prototype count: %d | Entry point: %s",
            tostring(decoded.version or "unknown"), #decoded.protos, tostring(decoded.entryPoint or "unknown")),
        "-- This is metadata decoded from bytecode, not runtime function execution or original source.",
        "",
    }

    for protoIndex, proto in ipairs(decoded.protos) do
        local protoId = tonumber(proto.index) or (protoIndex - 1)
        lines[#lines + 1] = string_format("[Proto %d] %s%s", protoId,
            tostring(proto.name or "<anonymous>"),
            protoId == decoded.entryPoint and " [ENTRY]" or "")
        lines[#lines + 1] = string_format("  Parameters: %d%s | Upvalues: %d | Max stack: %d",
            tonumber(proto.parameterCount) or 0,
            proto.isVararg and ", vararg" or "",
            tonumber(proto.upvalueCount) or 0,
            tonumber(proto.maxStackSize) or 0)
        lines[#lines + 1] = string_format("  Instructions: %d logical / %d words | Constants: %d | Debug info: %s",
            tonumber(proto.logicalInstructionCount) or #(proto.instructions or {}),
            tonumber(proto.instructionCount) or 0,
            #(proto.constants or {}),
            proto.hasDebugInfo and "available" or "not retained")

        if #(proto.upvalues or {}) > 0 then
            lines[#lines + 1] = "  Upvalues:"
            for _, upvalueInfo in ipairs(proto.upvalues) do
                lines[#lines + 1] = string_format("    [%d] %s",
                    tonumber(upvalueInfo.index) or -1,
                    tostring(upvalueInfo.name or "<unnamed>"))
            end
        end

        if #(proto.locals or {}) > 0 then
            lines[#lines + 1] = "  Locals:"
            for _, localInfo in ipairs(proto.locals) do
                lines[#lines + 1] = string_format("    %s = r%s (PC %s-%s)",
                    tostring(localInfo.name or "<unnamed>"),
                    tostring(localInfo.register or "?"),
                    tostring(localInfo.startPc or "?"),
                    tostring(localInfo.endPc or "?"))
            end
        end

        if #(proto.constants or {}) > 0 then
            lines[#lines + 1] = "  Constants:"
            for constantIndex, constant in ipairs(proto.constants) do
                local literal = formatConstLiteral(proto.constants, constantIndex - 1)
                if literal == nil then
                    local rawValue = constant and constant.value
                    literal = rawValue == nil and "<not represented>" or tostring(rawValue)
                    literal = tostring(literal):gsub("[\r\n]+", " ")
                    if #literal > 160 then
                        literal = string.sub(literal, 1, 157) .. "..."
                    end
                end
                lines[#lines + 1] = string_format("    [%d] %s = %s",
                    constantIndex - 1,
                    tostring(constant and constant.type or "unknown"),
                    literal)
            end
        end

        for _, warning in ipairs(proto.parseWarnings or {}) do
            lines[#lines + 1] = "  Parser warning: " .. tostring(warning):gsub("[\r\n]+", " ")
        end
        for _, warning in ipairs(proto.cfgWarnings or {}) do
            lines[#lines + 1] = "  CFG warning: " .. tostring(warning):gsub("[\r\n]+", " ")
        end
        lines[#lines + 1] = ""
    end

    return table_concat(lines, "\n")
end

local LastDecompileDiagnostics = nil

local function decompileImpl(script, config, providedBytecode)
    local diagnostics = {
        bytecodeAvailable = false,
        sourceGenerated = false,
        bytecodeBytes = 0,
        bytecodeVersion = nil,
        encodingKey = nil,
        protoCount = 0,
        logicalInstructionCount = 0,
        instructionWordCount = 0,
        opcodeCounts = {},
        unknownOpcodes = {},
        parserWarnings = {},
        cfgWarnings = {},
        failureStage = nil,
        failureReason = nil,
    }
    LastDecompileDiagnostics = diagnostics
    local bytecode, err = providedBytecode, nil
    if type(bytecode) ~= "string" or #bytecode == 0 then
        bytecode, err = getBytecode(script)
    end
    if not bytecode then
        diagnostics.failureStage = "bytecode"
        diagnostics.failureReason = tostring(err or "No bytecode was returned by the available client API.")
        return "-- Failed to dump bytecode: " .. tostring(err)
    end
    diagnostics.bytecodeAvailable = true
    diagnostics.bytecodeBytes = #bytecode
    clearDebugComments()
    local decoded, decodeErr = disassemble(bytecode, config)
    if not decoded then
        diagnostics.failureStage = "disassembly"
        diagnostics.failureReason = tostring(decodeErr or "Unknown bytecode parsing failure.")
        return "-- Failed to disassemble bytecode: " .. tostring(decodeErr)
    end
    diagnostics.bytecodeVersion = decoded.version
    diagnostics.encodingKey = decoded.encodingKey
    diagnostics.protoCount = decoded.protoCount or #(decoded.protos or {})
    if Config.includePrototypeInspector == true then
        diagnostics.prototypeReport = generatePrototypeReport(decoded)
    end
    diagnostics.prototypeCount = #(decoded.protos or {})
    diagnostics.constantCount = 0
    diagnostics.localMetadataCount = 0
    diagnostics.upvalueMetadataCount = 0
    for protoIndex, proto in ipairs(decoded.protos or {}) do
        if protoIndex % 16 == 0 then cooperativeCheckpoint() end
        diagnostics.instructionWordCount += tonumber(proto.instructionCount) or 0
        diagnostics.logicalInstructionCount += tonumber(proto.logicalInstructionCount) or #(proto.instructions or {})
        diagnostics.constantCount += #(proto.constants or {})
        diagnostics.localMetadataCount += #(proto.locals or {})
        diagnostics.upvalueMetadataCount += #(proto.upvalues or {})
        for _, insnData in ipairs(proto.instructions or {}) do
            local opcodeName = insnData.insn and insnData.insn.name or "UNKNOWN"
            diagnostics.opcodeCounts[opcodeName] = (diagnostics.opcodeCounts[opcodeName] or 0) + 1
            if string.sub(opcodeName, 1, 3) == "OP_" then
                diagnostics.unknownOpcodes[opcodeName] = (diagnostics.unknownOpcodes[opcodeName] or 0) + 1
            end
        end
        for _, warning in ipairs(proto.parseWarnings or {}) do
            table_insert(diagnostics.parserWarnings, string.format("Proto %d: %s", proto.index or -1, tostring(warning)))
        end
    end
    local entryProto = decoded.entryProto
    if not entryProto then
        diagnostics.failureStage = "entry-proto"
        diagnostics.failureReason = "No entry proto was present in the parsed bytecode."
        return "-- No entry proto"
    end
    local body = decompileProtoBody(entryProto, decoded, 0)
    if not body or body == "" then
        diagnostics.failureStage = "source-generation"
        diagnostics.failureReason = "No instructions or decompilation failed."
        return "-- No instructions or decompilation failed"
    end
    diagnostics.sourceGenerated = true
    local recoveredDebugLocalNames = 0
    local recoveredDebugUpvalueNames = 0
    for _, proto in ipairs(decoded.protos or {}) do
        for _, localInfo in ipairs(proto.locals or {}) do
            if localInfo and isValidIdentifier(localInfo.name) then
                recoveredDebugLocalNames = recoveredDebugLocalNames + 1
            end
        end
        for _, upvalueInfo in ipairs(proto.upvalues or {}) do
            if upvalueInfo and isValidIdentifier(upvalueInfo.name) then
                recoveredDebugUpvalueNames = recoveredDebugUpvalueNames + 1
            end
        end
        for _, warning in ipairs(proto.cfgWarnings or {}) do
            table_insert(diagnostics.cfgWarnings, string.format("Proto %d: %s", proto.index or -1, tostring(warning)))
        end
    end
    diagnostics.recoveredDebugLocalNames = recoveredDebugLocalNames
    diagnostics.recoveredDebugUpvalueNames = recoveredDebugUpvalueNames
    local debugComments = getDebugComments()
    local result = ""
    local reconstructionHeader = table_concat({
        "-- VELOX_SOURCE_RECONSTRUCTION: generated from Luau bytecode; this is not the original source file.",
        string_format("-- Debug names recovered: %d local(s), %d upvalue(s).", recoveredDebugLocalNames, recoveredDebugUpvalueNames),
    }, "\n")
    if debugComments ~= "" then
        result = reconstructionHeader .. "\n" .. debugComments .. "\n" .. body
    else
        result = reconstructionHeader .. "\n" .. body
    end

    if Config.debugMode then
        local disassemblyText = generateDisassemblyText(decoded)
        result = result .. "\n\n" .. disassemblyText
    end

    return result
end
local function canCompileLuauSource(source)
    if type(source) ~= "string" or type(loadstring) ~= "function" then
        return nil, "syntax checker unavailable"
    end
    local ok, chunk, compileError = pcall(loadstring, source)
    if not ok then
        return false, tostring(chunk)
    end
    if type(chunk) ~= "function" then
        return false, tostring(compileError or "syntax validation failed")
    end
    return true, nil
end

local function maskLuaStringLiterals(source)
    if type(source) ~= "string" or source == "" then
        return ""
    end

    local output = {}
    local length = #source
    local index = 1

    local function appendMasked(first, last)
        if last < first then return end
        local fragment = source:sub(first, last)
        fragment = fragment:gsub("[^\r\n]", " ")
        output[#output + 1] = fragment
    end

    local function longBracketAt(at)
        local equals = source:sub(at):match("^%[(=*)%[")
        if equals == nil then return nil end
        return "]" .. equals .. "]", at + #equals + 2
    end

    while index <= length do
        local pair = source:sub(index, index + 1)
        local char = source:sub(index, index)

        if pair == "--" then
            local closeToken, bodyStart = longBracketAt(index + 2)
            if closeToken then
                local closeStart = source:find(closeToken, bodyStart, true)
                local last = closeStart and (closeStart + #closeToken - 1) or length
                output[#output + 1] = source:sub(index, last)
                index = last + 1
            else
                local newline = source:find("\n", index + 2, true)
                local last = newline and (newline - 1) or length
                output[#output + 1] = source:sub(index, last)
                index = last + 1
            end
        elseif char == "'" or char == '"' or char == "`" then
            local quote = char
            local start = index
            index = index + 1
            while index <= length do
                local current = source:sub(index, index)
                if current == "\\" then
                    index = math.min(length + 1, index + 2)
                elseif current == quote then
                    index = index + 1
                    break
                else
                    index = index + 1
                end
            end
            appendMasked(start, index - 1)
        elseif char == "[" then
            local closeToken, bodyStart = longBracketAt(index)
            if closeToken then
                local closeStart = source:find(closeToken, bodyStart, true)
                local last = closeStart and (closeStart + #closeToken - 1) or length
                appendMasked(index, last)
                index = last + 1
            else
                output[#output + 1] = char
                index = index + 1
            end
        else
            output[#output + 1] = char
            index = index + 1
        end
    end

    return table.concat(output)
end

local function findUnresolvedReconstructionMarker(source)
    local lowered = string.lower(maskLuaStringLiterals(tostring(source or "")))
    local markers = {
        {token = "velox_unverified_capture_map", reason = "Unresolved closure capture mapping"},
        {token = "velox_missing_child_proto", reason = "Missing child prototype"},
        {token = "velox_diagnostic:", reason = "Control-flow or reconstruction diagnostic"},
        {token = "failed to build cfg", reason = "Control-flow graph construction failed"},
        {token = "failed to build ssa", reason = "SSA reconstruction failed"},
        {token = "failed to structure block", reason = "Control-flow block structuring failed"},
        {token = "velox_unsupported_opcode", reason = "Unsupported bytecode opcode"},
        {token = "__velox_invalid_register", reason = "Invalid register operand"},
        {token = "(not implemented)", reason = "Unimplemented reconstruction operation"},
    }
    for _, marker in ipairs(markers) do
        if lowered:find(marker.token, 1, true) then
            return marker.reason
        end
    end
    if lowered:find("_upval%d+") then
        return "Unresolved upvalue reference"
    end
    return nil
end

local function isUsableNativeSource(source)
    if type(source) ~= "string" then
        return false
    end
    local trimmed = source:match("^%s*(.-)%s*$") or source
    if trimmed == "" then
        return false
    end
    local lowered = string.lower(maskLuaStringLiterals(trimmed))
    local errorMarkers = {
        "unable to view source",
        "failed to decompile",
        "failed to dump bytecode",
        "failed to disassemble bytecode",
        "decompiler is not active",
        "not supported",
    }
    for _, marker in ipairs(errorMarkers) do
        if lowered:find(marker, 1, true) then
            return false
        end
    end
    return true
end

local NativeBackendInProgress = false
local function callOriginalExecutorDecompiler(script)
    if type(OriginalExecutorDecompiler) ~= "function" or script == nil or type(script) == "string" then
        return nil, "No original executor decompiler was captured."
    end
    if NativeBackendInProgress then
        return nil, "Native backend recursion was prevented."
    end
    NativeBackendInProgress = true
    local ok, result = pcall(OriginalExecutorDecompiler, script)
    NativeBackendInProgress = false
    if not ok then
        return nil, tostring(result)
    end
    if not isUsableNativeSource(result) then
        return nil, "The native backend returned empty or error text."
    end
    return result
end

local function decompiled(script, config, providedBytecode)
    local backendMode = Config.nativeBackendMode or "fallback"
    local nativeFirstError = nil

    local function validateNativeCandidate(nativeSource)
        if not isUsableNativeSource(nativeSource) then
            return false, "The native backend returned empty or error text."
        end
        local syntaxOk, syntaxError = canCompileLuauSource(nativeSource)
        if syntaxOk ~= true then
            return false, "Native output was not syntax-validated: " .. tostring(syntaxError or "syntax checker unavailable")
        end
        local unresolved = findUnresolvedReconstructionMarker(nativeSource)
        if unresolved then
            return false, "Native output contains a reconstruction placeholder: " .. tostring(unresolved)
        end
        return true, nil
    end

    local function acceptNative(nativeSource, diagnostics, reason, backendName)
        diagnostics = diagnostics or {}
        diagnostics.nativeBackendUsed = true
        diagnostics.nativeBackend = backendName or "executor-native"
        diagnostics.backend = backendName == "executor-native" and "executor-native" or "executor-native-fallback"
        diagnostics.nativeFallbackReason = reason and tostring(reason) or nil
        diagnostics.sourceGenerated = true
        diagnostics.syntaxValidated = true
        diagnostics.syntaxValidationError = nil
        if diagnostics.failureStage then diagnostics.veloxFailureStage = diagnostics.failureStage end
        if diagnostics.failureReason then diagnostics.veloxFailureReason = diagnostics.failureReason end
        diagnostics.failureStage = nil
        diagnostics.failureReason = nil
        LastDecompileDiagnostics = diagnostics
        return "-- VELOX_BACKEND: " .. (backendName == "executor-native" and "executor-provided decompiler" or "executor-native fallback") .. "\n" .. nativeSource
    end

    if backendMode == "native_first" then
        local nativeSource, nativeError = callOriginalExecutorDecompiler(script)
        if nativeSource then
            local candidateOk, candidateError = validateNativeCandidate(nativeSource)
            if candidateOk then
                LastDecompileDiagnostics = {
                    bytecodeAvailable = false,
                    sourceGenerated = true,
                    backend = "executor-native",
                    nativeBackend = "executor-native",
                    nativeBackendUsed = true,
                    nativeBackendMode = backendMode,
                    nativeFallbackReason = nil,
                }
                return acceptNative(nativeSource, LastDecompileDiagnostics, nil, "executor-native")
            end
            nativeFirstError = candidateError
        else
            nativeFirstError = nativeError
        end
        LastDecompileDiagnostics = {
            backend = "velox-bytecode",
            nativeBackendUsed = false,
            nativeBackendError = nativeFirstError,
        }
    end

    local ok, result = pcall(decompileImpl, script, config, providedBytecode)
    if ok and type(result) == "string" then
        local diagnostics = LastDecompileDiagnostics or {}

        local function hasUnknownOpcodeWarnings(candidateDiagnostics)
            for _, occurrenceCount in pairs(candidateDiagnostics.unknownOpcodes or {}) do
                if (tonumber(occurrenceCount) or 0) > 0 then
                    return true
                end
            end
            return false
        end

        local function isCleanVeloxCandidate(candidateSource, candidateDiagnostics)
            if type(candidateSource) ~= "string" or candidateSource == ""
                or candidateDiagnostics.sourceGenerated ~= true
                or candidateDiagnostics.failureStage ~= nil then
                return false
            end
            local syntaxOk = canCompileLuauSource(candidateSource)
            if syntaxOk ~= true then
                return false
            end
            if findUnresolvedReconstructionMarker(candidateSource) then
                return false
            end
            if #(candidateDiagnostics.parserWarnings or {}) > 0
                or #(candidateDiagnostics.cfgWarnings or {}) > 0
                or hasUnknownOpcodeWarnings(candidateDiagnostics) then
                return false
            end
            return true
        end

        local needsRecovery = false
        if Config.enableAlternateRecovery == true and diagnostics.sourceGenerated == true then
            needsRecovery = not isCleanVeloxCandidate(result, diagnostics)
        end
        if needsRecovery then
            local originalConservativeMode = Config.conservativeRegisters
            Config.conservativeRegisters = not originalConservativeMode
            local retryOk, retrySource = pcall(decompileImpl, script, config, providedBytecode)
            local retryDiagnostics = LastDecompileDiagnostics or {}
            Config.conservativeRegisters = originalConservativeMode

            diagnostics.recoveryAttempted = true
            diagnostics.recoverySelected = "original emission retained"
            if retryOk and type(retrySource) == "string"
                and isCleanVeloxCandidate(retrySource, retryDiagnostics) then
                result = retrySource
                diagnostics = retryDiagnostics
                diagnostics.recoveryAttempted = true
                diagnostics.recoverySelected = originalConservativeMode
                    and "alternate SSA emission selected"
                    or "conservative emission selected"
            end
            LastDecompileDiagnostics = diagnostics
        end
        if nativeFirstError then
            diagnostics.nativeBackendError = nativeFirstError
            diagnostics.nativeBackendMode = backendMode
            LastDecompileDiagnostics = diagnostics
        end
        local veloxSyntaxOk, veloxSyntaxError = canCompileLuauSource(result)
        diagnostics.syntaxValidated = veloxSyntaxOk
        diagnostics.syntaxValidationError = veloxSyntaxOk == false and tostring(veloxSyntaxError) or nil
        local unresolvedMarker = findUnresolvedReconstructionMarker(result)
        local hasParserWarnings = type(diagnostics.parserWarnings) == "table" and #diagnostics.parserWarnings > 0
        local hasCfgWarnings = type(diagnostics.cfgWarnings) == "table" and #diagnostics.cfgWarnings > 0
        local hasUnknownOpcodes = false
        if type(diagnostics.unknownOpcodes) == "table" then
            for _, occurrenceCount in pairs(diagnostics.unknownOpcodes) do
                if (tonumber(occurrenceCount) or 0) > 0 then
                    hasUnknownOpcodes = true
                    break
                end
            end
        end
        local shouldFallback = backendMode == "fallback" and (
            diagnostics.sourceGenerated ~= true
            or diagnostics.failureStage ~= nil
            or veloxSyntaxOk == false
            or unresolvedMarker ~= nil
            or hasParserWarnings
            or hasCfgWarnings
            or hasUnknownOpcodes
        )
        if shouldFallback then
            local fallbackReason = diagnostics.failureReason
            if veloxSyntaxOk == false then
                fallbackReason = "Velox output failed Luau syntax validation: " .. tostring(veloxSyntaxError)
            elseif unresolvedMarker then
                fallbackReason = unresolvedMarker
            elseif hasParserWarnings then
                fallbackReason = "Velox parser warning: " .. tostring(diagnostics.parserWarnings[1])
            elseif hasCfgWarnings then
                fallbackReason = "Velox control-flow warning: " .. tostring(diagnostics.cfgWarnings[1])
            elseif hasUnknownOpcodes then
                fallbackReason = "Velox encountered an unsupported or unknown opcode."
            end
            local nativeSource, nativeError = callOriginalExecutorDecompiler(script)
            if nativeSource then
                local candidateOk, candidateError = validateNativeCandidate(nativeSource)
                if candidateOk then
                    return acceptNative(nativeSource, diagnostics, fallbackReason or "Velox did not generate source.", "executor-native-fallback")
                end
                diagnostics.nativeBackendUsed = false
                diagnostics.nativeBackendError = candidateError
            else
                diagnostics.nativeBackendUsed = false
                diagnostics.nativeBackendError = nativeError
            end
            LastDecompileDiagnostics = diagnostics
        end
        return result
    end

    if not ok then
        LastDecompileDiagnostics = LastDecompileDiagnostics or {}
        if nativeFirstError then
            LastDecompileDiagnostics.nativeBackendError = nativeFirstError
            LastDecompileDiagnostics.nativeBackendMode = backendMode
        end
        LastDecompileDiagnostics.failureStage = "decompiler-internal"
        LastDecompileDiagnostics.failureReason = tostring(result)
        if backendMode == "fallback" then
            local nativeSource, nativeError = callOriginalExecutorDecompiler(script)
            if nativeSource then
                local candidateOk, candidateError = validateNativeCandidate(nativeSource)
                if candidateOk then
                    return acceptNative(nativeSource, LastDecompileDiagnostics, "Velox decompiler internal error: " .. tostring(result), "executor-native-fallback")
                end
                LastDecompileDiagnostics.nativeBackendError = candidateError
            else
                LastDecompileDiagnostics.nativeBackendError = nativeError
            end
        end
        return "-- Decompiler crashed internally: " .. tostring(result)
    end

    LastDecompileDiagnostics = LastDecompileDiagnostics or {}
    LastDecompileDiagnostics.failureStage = "decompiler-return"
    LastDecompileDiagnostics.failureReason = "Decompiler returned nil instead of string."
    return "-- Decompiler returned nil instead of string"
end
local arithOpSymbols = {
	ADD = "+", SUB = "-", MUL = "*", DIV = "/", MOD = "%", POW = "^",
}
local function formatValue(val)
	if val == nil then
		return "nil"
	elseif type(val) == "boolean" then
		return val and "true" or "false"
	elseif type(val) == "number" then
		return tostring(val)
	elseif type(val) == "string" then
		return string_format("%q", val)
	elseif type(val) == "table" then
		local items = {}
		local isArray = true
		local maxIdx = 0
		for k, v in pairs(val) do
			if type(k) == "number" then
				if k > maxIdx then
					maxIdx = k
				end
			else
				isArray = false
				break
			end
		end
		if isArray and maxIdx > 0 then
			for i = 1, maxIdx do
				items[#items + 1] = formatValue(val[i])
			end
			return "{" .. table_concat(items, ", ") .. "}"
		else
			for k, v in pairs(val) do
				if type(k) == "string" and isValidIdentifier(k) then
					items[#items + 1] = k .. " = " .. formatValue(v)
				else
					items[#items + 1] = "[" .. formatValue(k) .. "] = " .. formatValue(v)
				end
			end
			return "{" .. table_concat(items, ", ") .. "}"
		end
	elseif type(val) == "vector" then
		return string_format("Vector3.new(%g, %g, %g)", val[1], val[2], val[3])
	elseif type(val) == "userdata" then
		return "nil  -- userdata cannot be represented"
	else
		return "nil  -- unknown type: " .. type(val)
	end
end
generateCode = function(insn, insnData, strings, regValues, trackedValues, proto, regNames, regContents, upvalueMapping, block, ssaVariables, pendingSelfCalls)
	pendingSelfCalls = pendingSelfCalls or {}
	local n = insn.name
	local A = insn.A or 0
	local B = insn.B or 0
	local C = insn.C or 0
	local D = insn.D
	local E = insn.E
	local auxWord = insnData.aux
	local function getUpvalName(upvalIndex)
		if upvalueMapping and upvalueMapping[upvalIndex] then
			return upvalueMapping[upvalIndex]
		end
		local upvalName = proto and proto.upvalues and proto.upvalues[upvalIndex + 1] and proto.upvalues[upvalIndex + 1].name
		if upvalName then
			return upvalName
		end
		return ("_upval" .. tostring(upvalIndex))
	end
    local maxStackSize = tonumber(proto and proto.maxStackSize)
	local function noteInvalidRegister(r)
			local warning = string.format("Invalid register operand passed to instruction source generation: %s (max stack size: %s)", tostring(r), tostring(maxStackSize or "unknown"))
			proto.cfgWarnings = proto.cfgWarnings or {}
			if not proto._invalidRegisterWarning then
				table_insert(proto.cfgWarnings, warning)
				proto._invalidRegisterWarning = true
			end
			return "__VELOX_INVALID_REGISTER"
		end
	local function isValidRegisterOperand(r)
		return type(r) == "number" and r >= 0 and r <= 254 and r % 1 == 0
            and (maxStackSize == nil or r < maxStackSize)
	end
	local function getReg(r, ssaVersion)

		r = tonumber(r) or r
		if not isValidRegisterOperand(r) then
			return noteInvalidRegister(r)
		end
        if Config.conservativeRegisters then
            local stableName = regNames[r] or ("r" .. tostring(r))
            regNames[r] = stableName
            regValues[r] = true
            regValues[stableName] = true
            return stableName
        end

		if insnData and insnData.variable and insnData.variable.register == r and insnData.variable.ssaVersion == ssaVersion then
			return insnData.variable.name
		end

		if insnData and insnData.ssaVersions and insnData.ssaVersions[r] then
			local sourceSSAVersion = insnData.ssaVersions[r]
			if ssaVariables then
				local varKey = r .. "_" .. sourceSSAVersion
				if ssaVariables[varKey] then
					local varName = ssaVariables[varKey].name
					if regValues and not regValues[varName] then
						regValues[varName] = true
					end
					return varName
				end
			end
		end

		if ssaVariables then
			local targetSSAVersion = ssaVersion
			if not targetSSAVersion then
				targetSSAVersion = 1
				local maxVersion = 1
				for varKey, _ in pairs(ssaVariables) do
					local reg, version = varKey:match("^(%d+)_(%d+)$")
					if reg == tostring(r) and tonumber(version) and tonumber(version) > maxVersion then
						maxVersion = tonumber(version)
					end
				end
				targetSSAVersion = maxVersion
			end
			local varKey = r .. "_" .. targetSSAVersion
			if ssaVariables[varKey] then
				local varName = ssaVariables[varKey].name

				varName = varName:gsub("_%d+$", "")
				if regValues and not regValues[varName] then
					regValues[varName] = true
				end
				return varName
			end
		end

		if proto and proto.locals then
			for _, localInfo in ipairs(proto.locals) do
				if localInfo.register == r and localInfo.name then
					if not regNames[r] then
						regNames[r] = localInfo.name
					end
					return regNames[r]
				end
			end
		end

		local trackedKey = r .. "_" .. (ssaVersion or 1)
		if trackedValues and trackedValues[trackedKey] and isValidIdentifier(trackedValues[trackedKey]) then
			local trackedName = trackedValues[trackedKey]
			if not regNames[trackedKey] then
				regNames[trackedKey] = trackedName
				regNames._usedNames[trackedName] = true
			end
			return regNames[trackedKey]
		end

		local baseName = "r" .. tostring(r)

		local key = r .. "_" .. (ssaVersion or 1)

		if not regNames[key] then
			regNames[key] = baseName
			regNames._usedNames[baseName] = true
		else

			regNames[key] = baseName
		end
		if not regValues[r] then
			regValues[r] = true
		end
		return baseName
	end
	local function isSingleUseConstant(r)
		if not block or not block.instructions then
			return nil
		end
		for _, insnData in ipairs(block.instructions) do
			if insnData.insn and insnData.insn.A == r and insnData.useCount == 1 then
				local n = insnData.insn.name
				if n == "LOADK" or n == "LOADN" or n == "LOADB" then
					if insnData.constantValue ~= nil then
						return insnData.constantValue
					end
					return insnData.trackedValue
				end
			end
		end
		return nil
	end
	local function getRegContent(r, ssaVersion)
		r = tonumber(r) or r
		if not isValidRegisterOperand(r) then
			return noteInvalidRegister(r)
		end
        if Config.conservativeRegisters then
            return getReg(r, ssaVersion)
        end
		if ssaVariables and ssaVersion then
			local varKey = r .. "_" .. ssaVersion
			if ssaVariables[varKey] then
				return ssaVariables[varKey].name
			end
		end

		local singleUseConst = isSingleUseConstant(r)
		if singleUseConst ~= nil then
			if type(singleUseConst) == "string" then
				return string_format("%q", singleUseConst)
			end

			if singleUseConst == true or singleUseConst == false or singleUseConst == nil then
				return tostring(singleUseConst)
			end

		end
		if regContents and regContents[r] and type(regContents[r]) == "string" then
			local content = regContents[r]
			if content and not content:match("^table:") and not content:match("^function:") and not content:match("^userdata:") and not content:match("tostring[.%[]") and not content:match("tonumber[.%[]") then

				if content:match("^[%a_][%w_%.]*$") or content == "true" or content == "false" or content == "nil" or content:match("^Enum%.") then

					if not tonumber(content) then
						return content
					end
				end
			end
		end
		local regName = getReg(r)
		if regName and type(regName) == "string" and (regName:match("^table:") or regName:match("^function:") or regName:match("^userdata:")) then
			return "r" .. tostring(r)
		end
		return regName
	end
	local function declReg(r)
		r = tonumber(r) or r
		if not isValidRegisterOperand(r) then
			return noteInvalidRegister(r) .. " = "
		end
		local existingName = regNames[r]
		local originalName = regNames._original and regNames._original[r]
		if existingName and existingName ~= "r" .. tostring(r) and not existingName:match("^r%d+_%d+$") then
			if originalName and originalName ~= existingName then
				local baseName = "r" .. tostring(r)
				local counter = 0
				local newName = baseName
				while regNames._usedNames[newName] do
					counter = counter + 1
					newName = baseName .. counter
				end
				regNames[r] = newName
				regNames._usedNames[newName] = true
				regValues[newName] = true
				return newName .. " = "
			end
			regNames._original = regNames._original or {}
			regNames._original[r] = existingName
		end
		local varName = getReg(r)

		if varName:match("^r%d+_%d+$") then
			if not regValues[varName] then
				regValues[varName] = true
				return "local " .. varName .. " = "
			end
			return varName .. " = "
		end
		if not regValues[varName] then
			regValues[varName] = true
			return "local " .. varName .. " = "
		end
		return varName .. " = "
	end
	local function declRegNew(r)
		return getReg(r) .. " = "
	end
	local function updateRegContent(r, expr)
		r = tonumber(r) or r
		if not isValidRegisterOperand(r) then
			noteInvalidRegister(r)
			return
		end
		if expr and type(expr) == "string" then

			if expr:match("^table:") or expr:match("^function:") or expr:match("^userdata:") then
				regContents[r] = nil

			elseif expr:match("^[%a_][%w_%.]*$") or expr == "true" or expr == "false" or expr == "nil" or expr:match("^Enum%.") then

				if not tonumber(expr) then
					regContents[r] = expr
				else
					regContents[r] = nil
				end
			else
				regContents[r] = nil
			end
		else
			regContents[r] = nil
		end
	end
	if n == "NOP" then
		return nil
	elseif n == "BREAK" then
		return nil
	elseif n == "LOADNIL" then
		updateRegContent(A, "nil")
		if regValues[A] then
			return declRegNew(A) .. "nil"
		end
		return declReg(A) .. "nil"
	elseif n == "LOADB" then
		if insnData.consumedByInlining then
			return nil
		end
		local val = (B ~= 0) and "true" or "false"
		updateRegContent(A, val)
		if regValues[A] then
			return declRegNew(A) .. val
		end
		return declReg(A) .. val
	elseif n == "LOADN" then
		if insnData.consumedByInlining then
			return nil
		end
		updateRegContent(A, tostring(D))
		if regValues[A] then
			return declRegNew(A) .. tostring(D)
		end
		return declReg(A) .. tostring(D)
	elseif n == "LOADK" then
		if insnData.consumedByInlining then
			return nil
		end
		local constEntry = proto.constants and proto.constants[D + 1]
		if constEntry then
			if constEntry.type == "vector" then
				local v = constEntry.value
				local val = string_format("Vector3.new(%g, %g, %g)", v[1], v[2], v[3])
				updateRegContent(A, val)
				if regValues[A] then
					return declRegNew(A) .. val
				end
				return declReg(A) .. val
			elseif constEntry.type == "class" then
				local className = constEntry.className and constEntry.className.value
				local val = className and string_format("%q", className) or "nil"
				updateRegContent(A, val)
				if regValues[A] then
					return declRegNew(A) .. val
				end
				return declReg(A) .. val
			elseif constEntry.type == "table+k" then
				local pairs_ = constEntry.value
				local items = {}
				for _, pair in ipairs(pairs_) do
					local key = pair.key and pair.key.value
					local val = pair.value and pair.value.value
					if key and val then
						if type(key) == "string" and isValidIdentifier(key) then
							items[#items + 1] = key .. " = " .. formatValue(val)
						else
							items[#items + 1] = "[" .. formatValue(key) .. "] = " .. formatValue(val)
						end
					end
				end
				local val = "{" .. table_concat(items, ", ") .. "}"
				updateRegContent(A, val)
				if regValues[A] then
					return declRegNew(A) .. val
				end
				return declReg(A) .. val
			elseif constEntry.type == "string" and type(constEntry.value) == "string" then
				local val = string_format("%q", constEntry.value)
				updateRegContent(A, val)
				if regValues[A] then
					return declRegNew(A) .. val
				end
				return declReg(A) .. val
			elseif constEntry.type == "number" then
				local val = tostring(constEntry.value)
				updateRegContent(A, val)
				if regValues[A] then
					return declRegNew(A) .. val
				end
				return declReg(A) .. val
			elseif constEntry.type == "boolean" then
				local val = tostring(constEntry.value)
				updateRegContent(A, val)
				if regValues[A] then
					return declRegNew(A) .. val
				end
				return declReg(A) .. val
			elseif constEntry.type == "nil" then
				updateRegContent(A, "nil")
				if regValues[A] then
					return declRegNew(A) .. "nil"
				end
				return declReg(A) .. "nil"
			elseif constEntry.type == "table" then

				local items = {}
				for _, val in ipairs(constEntry.value) do
					items[#items + 1] = formatValue(val)
				end
				local val = "{" .. table_concat(items, ", ") .. "}"
				updateRegContent(A, val)
				if regValues[A] then
					return declRegNew(A) .. val
				end
				return declReg(A) .. val
			end
		end
		updateRegContent(A, "nil")
		if regValues[A] then
			return declRegNew(A) .. "nil"
		end
		return declReg(A) .. "nil"
	elseif n == "MOVE" then
		if A == B then
			return nil
		end
		local content = getRegContent(B, insnData.ssaVersions and insnData.ssaVersions[B])
		if content and type(content) == "string" then
			if content:match("tostring[.%[]") or content:match("tonumber[.%[]") or content:match("type[.%[]") or
			   content:match("typeof[.%[]") or content:match("print[.%[]") or content:match("assert[.%[]") or
			   content:match("error[.%[]") or content:match("ipairs[.%[]") or content:match("pairs[.%[]") then
				content = nil
			end
		end
		updateRegContent(A, content)
		if regValues[A] then
			return declRegNew(A) .. getReg(B, insnData.ssaVersions and insnData.ssaVersions[B])
		end
		return declReg(A) .. getReg(B, insnData.ssaVersions and insnData.ssaVersions[B])
	elseif n == "GETGLOBAL" then
		local s = resolveConstString(proto and proto.constants, auxWord)
		local ref = s and formatGlobalRef(s) or ("K[" .. tostring(auxWord) .. "]")
		if regValues[A] then
			return declRegNew(A) .. ref
		end
		return declReg(A) .. ref
	elseif n == "SETGLOBAL" then
		local s = resolveConstString(proto and proto.constants, auxWord)
		local ref = s and formatGlobalRef(s) or ("K[" .. tostring(auxWord) .. "]")
		return ref .. " = " .. getReg(A, insnData.ssaVersions and insnData.ssaVersions[A])
	elseif n == "GETUPVAL" then
		local upvalName = getUpvalName(B)

		if upvalName and upvalName:match("^_upval%d+$") then
			upvalName = upvalName:gsub("_upval", "upval")
		end
		updateRegContent(A, upvalName)
		if regValues[A] then
			return declRegNew(A) .. (upvalName or "nil")
		end
		return declReg(A) .. (upvalName or "nil")
	elseif n == "SETUPVAL" then
		local upvalName = getUpvalName(B)

		if upvalName and upvalName:match("^_upval%d+$") then
			upvalName = upvalName:gsub("_upval", "upval")
		end
		return (upvalName or "nil") .. " = " .. getReg(A, insnData.ssaVersions and insnData.ssaVersions[A])
	elseif n == "GETIMPORT" then
		if insnData.consumedByInlining then
			return nil
		end
		local path = insnData.importPath or decodeAux(insn, auxWord, strings, proto and proto.constants)
		if not path or path == "" then
			updateRegContent(A, nil)
			if regValues[A] then
				return declRegNew(A) .. "nil"
			end
			return declReg(A) .. "nil"
		end
		if path:match("^Enum%.") then
			insnData.isEnum = true
		end
		updateRegContent(A, path)
		if regValues[A] then
			return declRegNew(A) .. path
		end
		return declReg(A) .. path
	elseif n == "GETTABLE" then
		local base = getReg(B, insnData.ssaVersions and insnData.ssaVersions[B])
		local index = getReg(C, insnData.ssaVersions and insnData.ssaVersions[C])
		local expr = (base or "nil") .. "[" .. (index or "nil") .. "]"
		updateRegContent(A, expr)
		if regValues[A] then
			return declRegNew(A) .. expr
		end
		return declReg(A) .. expr
	elseif n == "SETTABLE" then
		return getReg(A, insnData.ssaVersions and insnData.ssaVersions[A]) .. "[" .. getReg(C, insnData.ssaVersions and insnData.ssaVersions[C]) .. "] = " .. getReg(B, insnData.ssaVersions and insnData.ssaVersions[B])
	elseif n == "GETTABLEKS" then
		local s = resolveConstString(proto and proto.constants, auxWord)
		if s and s == "" then
			updateRegContent(A, nil)
			if regValues[A] then
				return declRegNew(A) .. "nil  -- GETTABLEKS with empty key (failed reconstruction)"
			end
			return declReg(A) .. "nil  -- GETTABLEKS with empty key (failed reconstruction)"
		end
		local base = getReg(B, insnData.ssaVersions and insnData.ssaVersions[B])
		local expr
		if s and isValidIdentifier(s) then
			expr = base .. "." .. s
		else
			local key = s and string_format("%q", s) or ("K[" .. tostring(auxWord) .. "]")
			expr = base .. "[" .. key .. "]"
		end
		updateRegContent(A, nil)
		if regValues[A] then
			return declRegNew(A) .. expr
		end
		return declReg(A) .. expr
	elseif n == "PROPERTYCHAIN" then
		local fields = insn.fields or {}
		local base = getReg(B, insnData.ssaVersions and insnData.ssaVersions[B])
		local expr = base
		for _, field in ipairs(fields) do
			if field and isValidIdentifier(field) then
				expr = expr .. "." .. field
			else
				local key = field and string_format("%q", field) or ("K[" .. tostring(field) .. "]")
				expr = expr .. "[" .. key .. "]"
			end
		end
		updateRegContent(A, expr)
		local lastField = fields[#fields]
		if not Config.conservativeRegisters and lastField and isValidIdentifier(lastField) then
			local existingName = regNames[A]
			if existingName and existingName ~= "r" .. tostring(A) and not existingName:match("^r%d+_%d+$") and regValues[existingName] then
				regNames._shadowCount = regNames._shadowCount or {}
				regNames._shadowCount[A] = (regNames._shadowCount[A] or 0) + 1
				local newName = "r" .. tostring(A) .. "_" .. tostring(regNames._shadowCount[A])
				regNames[A] = newName
				regNames._usedNames[newName] = true
				regValues[newName] = true
				return "local " .. newName .. " = " .. expr
			end
			local newName = lastField
			local counter = 0
			while regNames._usedNames[newName] do
				counter = counter + 1
				newName = lastField .. counter
			end
			regNames[A] = newName
			regValues[newName] = true
			regNames._usedNames[newName] = true
			return "local " .. newName .. " = " .. expr
		end
		if regValues[A] then
			return declRegNew(A) .. expr
		end
		return declReg(A) .. expr
	elseif n == "SETTABLEKS" then
		local s = resolveConstString(proto and proto.constants, auxWord)
		if s and s == "" then
			return "-- SETTABLEKS with empty key (failed reconstruction)"
		end
		local base = getReg(B, insnData.ssaVersions and insnData.ssaVersions[B])
		if s and isValidIdentifier(s) then
			return base .. "." .. s .. " = " .. getReg(A, insnData.ssaVersions and insnData.ssaVersions[A])
		else
			local key = s and string_format("%q", s) or ("K[" .. tostring(auxWord) .. "]")
			return base .. "[" .. key .. "] = " .. getReg(A, insnData.ssaVersions and insnData.ssaVersions[A])
		end
	elseif n == "GETTABLEN" then
		if regValues[A] then
			return declRegNew(A) .. getReg(B, insnData.ssaVersions and insnData.ssaVersions[B]) .. "[" .. tostring(C + 1) .. "]"
		end
		return declReg(A) .. getReg(B, insnData.ssaVersions and insnData.ssaVersions[B]) .. "[" .. tostring(C + 1) .. "]"
	elseif n == "SETTABLEN" then
		return getReg(B, insnData.ssaVersions and insnData.ssaVersions[B]) .. "[" .. tostring(C + 1) .. "] = " .. getReg(A, insnData.ssaVersions and insnData.ssaVersions[A])
	elseif n == "NEWCLOSURE" then
		local childProto = decoded and decoded.protos and decoded.protos[D + 1]
		local protoName = childProto and childProto.name or ("function_" .. tostring(D))
		local existingName = regNames[A]
		if not Config.conservativeRegisters and existingName and existingName ~= "r" .. tostring(A) and not existingName:match("^r%d+_%d+$") then
			local baseName = "r" .. tostring(A)
			local counter = 0
			local newName = baseName
			while regNames._usedNames[newName] do
				counter = counter + 1
				newName = baseName .. counter
			end
			regNames[A] = newName
			regNames._usedNames[newName] = true
			regValues[newName] = true
			return "local " .. newName .. " = function " .. protoName .. "() end"
		end
		if regValues[A] then
			return declRegNew(A) .. "function " .. protoName .. "() end"
		end
		return declReg(A) .. "function " .. protoName .. "() end"
	elseif n == "NAMECALL" then
		local A = insn.A or 0
		local B = insn.B or 0
		local methodName = insnData.methodName or resolveConstString(proto and proto.constants, auxWord)
		if not methodName or methodName == "" then
			return nil
		end
		local obj = getReg(B, insnData.ssaVersions and insnData.ssaVersions[B])

		if obj and (tonumber(obj) or obj == "true" or obj == "false" or obj == "nil") then
			obj = "r" .. tostring(B)
		end

		pendingSelfCalls[A] = {obj = obj, method = methodName, pc = insnData.pc}
		return nil
	elseif n == "METHODCALL" then
		local methodName = insn.methodName
		local objReg = B
		local args = insn.args or {}
		if not methodName or methodName == "" then
			return nil
		end

		if not Config.conservativeRegisters and insnData.serviceName and isValidIdentifier(insnData.serviceName) then
			local serviceName = insnData.serviceName
			local existingName = regNames[A]
			if not existingName or existingName == "r" .. tostring(A) or existingName:match("^r%d+_%d+$") then
				local obj
				if not Config.conservativeRegisters and insnData.trackedB and type(insnData.trackedB) == "string" then
					local tracked = insnData.trackedB
					if not tracked:match("^r%d+$") and not tracked:match("^p%d+$") and not tracked:match("^upval%d+$") then
						obj = tracked
					else
						obj = getRegContent(objReg, insnData.ssaVersions and insnData.ssaVersions[objReg])
					end
				else
					obj = getRegContent(objReg, insnData.ssaVersions and insnData.ssaVersions[objReg])
				end

				if obj and tonumber(obj) then
					obj = getReg(objReg, insnData.ssaVersions and insnData.ssaVersions[objReg])
				end

				local callStr = (obj or "nil") .. ":" .. methodName .. "(" .. string_format("%q", serviceName) .. ")"
				return "local " .. serviceName .. " = " .. callStr
			end
		end

		if not Config.conservativeRegisters and insnData.childName and isValidIdentifier(insnData.childName) then
			local childName = insnData.childName
			local existingName = regNames[A]
			if not existingName or existingName == "r" .. tostring(A) or existingName:match("^r%d+_%d+$") then
				local obj
				if not Config.conservativeRegisters and insnData.trackedB and type(insnData.trackedB) == "string" then
					local tracked = insnData.trackedB
					if not tracked:match("^r%d+$") and not tracked:match("^p%d+$") and not tracked:match("^upval%d+$") then
						obj = tracked
					else
						obj = getRegContent(objReg, insnData.ssaVersions and insnData.ssaVersions[objReg])
					end
				else
					obj = getRegContent(objReg, insnData.ssaVersions and insnData.ssaVersions[objReg])
				end

				if obj and tonumber(obj) then
					obj = getReg(objReg, insnData.ssaVersions and insnData.ssaVersions[objReg])
				end

				local callStr = (obj or "nil") .. ":" .. methodName .. "(" .. string_format("%q", childName) .. ")"
				return "local " .. childName .. " = " .. callStr
			end
		end
		local argStrs = {}
		for idx, argReg in ipairs(args) do
			local argValue = nil
			if not Config.conservativeRegisters and insnData.inlineArgs and insnData.inlineArgs[idx] then
				local inlineArg = insnData.inlineArgs[idx]
				if type(inlineArg) == "table" and inlineArg.value ~= nil and inlineArg.type then
					if inlineArg.type == "string" then
						argValue = string_format("%q", inlineArg.value)
					elseif inlineArg.type == "number" then
						argValue = tostring(inlineArg.value)
					elseif inlineArg.type == "boolean" then
						argValue = inlineArg.value and "true" or "false"
					else
						argValue = tostring(inlineArg.value)
					end
				elseif type(inlineArg) == "string" then
					argValue = string_format("%q", inlineArg)
				else
					argValue = tostring(inlineArg)
				end
			else
				local argContent = getRegContent(argReg, insnData.ssaVersions and insnData.ssaVersions[argReg])
				local argSSAVersion = insnData.ssaVersions and insnData.ssaVersions[argReg]
				if argContent and argContent ~= getReg(argReg, argSSAVersion) then
					argValue = argContent
				else
					argValue = getReg(argReg, argSSAVersion)
				end
			end
			argStrs[#argStrs + 1] = argValue
		end
		local obj
		if not Config.conservativeRegisters and insnData.trackedB and type(insnData.trackedB) == "string" then
			local tracked = insnData.trackedB
			if not tracked:match("^r%d+$") and not tracked:match("^p%d+$") and not tracked:match("^upval%d+$") then
				obj = tracked
			else
				obj = getRegContent(objReg, insnData.ssaVersions and insnData.ssaVersions[objReg])
			end
		else
			obj = getRegContent(objReg, insnData.ssaVersions and insnData.ssaVersions[objReg])
		end
		local callStr
		if methodName and methodName:match("^[%a_][%w_]*$") then
			callStr = (obj or "nil") .. ":" .. methodName .. "(" .. table_concat(argStrs, ", ") .. ")"
		else
			callStr = (obj or "nil") .. "[" .. string_format("%q", methodName or "") .. "](" .. table_concat(argStrs, ", ") .. ")"
		end
		callStr = callStr:gsub("table: 0x%x+", "nil --[[table reference removed]]")
		callStr = callStr:gsub("function: 0x%x+", "nil --[[function reference removed]]")
		callStr = callStr:gsub("userdata: 0x%x+", "nil --[[userdata reference removed]]")
		updateRegContent(A, callStr)
		local C = insn.C or 0
		if C > 1 then
			local rets = {}
			local isLocal = false
			for i = 0, C - 2 do
				if not regValues[A + i] then
					isLocal = true
					regValues[A + i] = true
				end
				rets[#rets + 1] = getReg(A + i, insnData.ssaVersions and insnData.ssaVersions[A + i])
			end
			local prefix = isLocal and "local " or ""
			return prefix .. table_concat(rets, ", ") .. " = " .. callStr
		else
			return declReg(A) .. callStr
		end
	elseif n == "CALL" then
		local pendingSelf = pendingSelfCalls[A]
		if pendingSelf then
			pendingSelfCalls[A] = nil
			local args = {}
			if B == nil or B == 0 then

				local prevMultretExpr = nil
				if block and block.instructions then
					local prevInsnData = nil
					for _, id2 in ipairs(block.instructions) do
						if id2 == insnData then break end
						prevInsnData = id2
					end
					if prevInsnData then
						local pn = prevInsnData.insn.name
						if (pn == "CALL" or pn == "NAMECALL" or pn == "METHODCALL") and (prevInsnData.insn.C or 0) == 0 then
							prevMultretExpr = getRegContent(prevInsnData.insn.A, prevInsnData.ssaVersions and prevInsnData.ssaVersions[prevInsnData.insn.A])
						elseif pn == "VARARG" and (prevInsnData.insn.B or 0) == 0 then
							prevMultretExpr = "..."
						end
					end
				end
				if prevMultretExpr then
					args[#args + 1] = prevMultretExpr
				end
			else
				for argIdx = 2, B - 1 do
					local argReg = A + argIdx
					args[#args + 1] = getRegContent(argReg, insnData.ssaVersions and insnData.ssaVersions[argReg])
						or getReg(argReg, insnData.ssaVersions and insnData.ssaVersions[argReg])
				end
			end
			local callStr

			local objStr = pendingSelf.obj or "r" .. tostring(A + 1)
			local receiverRegister = objStr:match("^r(%d+)$")
			if receiverRegister then
				objStr = getRegContent(tonumber(receiverRegister), nil) or objStr
			end
			local methodStr = pendingSelf.method or "unknown"
			if not isValidIdentifier(methodStr) then
				methodStr = string_format("%q", methodStr)
			end
			callStr = objStr .. ":" .. methodStr .. "(" .. table_concat(args, ", ") .. ")"
			callStr = callStr:gsub("table: 0x%x+", "nil --[[table reference removed]]")
			callStr = callStr:gsub("function: 0x%x+", "nil --[[function reference removed]]")
			callStr = callStr:gsub("userdata: 0x%x+", "nil --[[userdata reference removed]]")
			updateRegContent(A, callStr)
			if C > 1 then
				local rets = {}
				local isLocal = false
				for i = 0, C - 2 do
					if not regValues[A + i] then
						isLocal = true
						regValues[A + i] = true
						regContents[A + i] = nil
					end
					rets[#rets + 1] = getReg(A + i, insnData.ssaVersions and insnData.ssaVersions[A + i])
				end
				local prefix = isLocal and "local " or ""
				return prefix .. table_concat(rets, ", ") .. " = " .. callStr
			else
				regContents[A] = nil
				return declReg(A) .. callStr
			end
		end
		local func = getRegContent(A, insnData.ssaVersions and insnData.ssaVersions[A])
		local regName = getReg(A, insnData.ssaVersions and insnData.ssaVersions[A])

		local isEnumCall = false
		if block and block.instructions then
			for _, insnData2 in ipairs(block.instructions) do
				if insnData2.insn.name == "GETIMPORT" and insnData2.insn.A == A and insnData2.isEnum then
					isEnumCall = true
					break
				end
			end
		end

		if isEnumCall then
			if insnData.inlinedImportPath then
				func = insnData.inlinedImportPath
			elseif regName and regName ~= "r" .. tostring(A) and not regName:match("^r%d+_%d+$") then
				func = regName
			else
				func = getReg(A, insnData.ssaVersions and insnData.ssaVersions[A])
			end
			if regValues[A] then
				return declRegNew(A) .. func
			end
			return declReg(A) .. func
		end

		if insnData.inlinedImportPath then
			func = insnData.inlinedImportPath
		elseif regName and regName ~= "r" .. tostring(A) and not regName:match("^r%d+_%d+$") then
			func = regName
		elseif func and (func:match("%.") or func:match("%[")) then
			func = func
		elseif func == "nil" or func == "r" .. tostring(A) then
			func = regName
		elseif func and (func:match("^r%d+$") or func:match("^r%d+_%d+$")) then
			func = regName
		elseif func and func:match("^%w+$") and not func:match("%.") and not func:match("%[") then
			func = regName
		elseif func then
			func = regName
		else
			func = regName
		end

		local args = {}
		if B ~= nil and B > 0 then
			for argIdx = 1, B - 1 do
				local argReg = A + argIdx
				local argValue = nil
				if argReg == A then
					argValue = func
				else
					local inlinedConst = nil
					if not Config.conservativeRegisters and block and block.instructions then
						for _, insnData2 in ipairs(block.instructions) do
							if insnData2.insn.A == argReg then
								if insnData2.insn.name == "LOADK" and insnData2.constantValue then
									if insnData2.constantType == "string" then
										inlinedConst = string_format("%q", insnData2.constantValue)
									elseif insnData2.constantType == "number" then
										inlinedConst = tostring(insnData2.constantValue)
									elseif insnData2.constantType == "boolean" then
										inlinedConst = insnData2.constantValue and "true" or "false"
									end
									break
								elseif insnData2.insn.name == "LOADN" then
									inlinedConst = tostring(insnData2.insn.D)
									break
								elseif insnData2.insn.name == "LOADB" then
									inlinedConst = (insnData2.insn.B ~= 0) and "true" or "false"
									break
								end
							end
						end
					end

					if inlinedConst then
						argValue = inlinedConst
					else
						local argContent = getRegContent(argReg, insnData.ssaVersions and insnData.ssaVersions[argReg])
						local argSSAVersion = insnData.ssaVersions and insnData.ssaVersions[argReg]
						if argContent and (argContent:match("^table:") or argContent:match("^function:") or argContent:match("^userdata:")) then
							argValue = getReg(argReg, argSSAVersion)
						else
							local argRegName = getReg(argReg, argSSAVersion)
							if argRegName and argRegName ~= "r" .. tostring(argReg) and not argRegName:match("^r%d+_%d+$") then
								argValue = argRegName
							else
								argValue = argRegName
							end
						end
					end
				end
				args[#args + 1] = argValue or getReg(argReg, insnData.ssaVersions and insnData.ssaVersions[argReg])
			end
		elseif B == 0 then

			local prevMultretExpr = nil
			if block and block.instructions then
				local prevInsnData = nil
				for _, id2 in ipairs(block.instructions) do
					if id2 == insnData then break end
					prevInsnData = id2
				end
				if prevInsnData then
					local pn = prevInsnData.insn.name
					if (pn == "CALL" or pn == "NAMECALL" or pn == "METHODCALL") and (prevInsnData.insn.C or 0) == 0 then
						prevMultretExpr = getRegContent(prevInsnData.insn.A, prevInsnData.ssaVersions and prevInsnData.ssaVersions[prevInsnData.insn.A])
					elseif pn == "VARARG" and (prevInsnData.insn.B or 0) == 0 then
						prevMultretExpr = "..."
					end
				end
			end
			if prevMultretExpr then
				args[#args + 1] = prevMultretExpr
			end
		end

		local callStr = func .. "(" .. table_concat(args, ", ") .. ")"

		callStr = callStr:gsub("table: 0x%x+", "nil --[[table reference removed]]")
		callStr = callStr:gsub("function: 0x%x+", "nil --[[function reference removed]]")
		callStr = callStr:gsub("userdata: 0x%x+", "nil --[[userdata reference removed]]")

		if not insnData.inlinedImportPath and block and block.instructions then
			for _, insnData2 in ipairs(block.instructions) do
				if insnData2.insn.name == "GETIMPORT" and insnData2.insn.A == A and insnData2.importPath and not insnData2.isEnum then
					func = insnData2.importPath
					callStr = func .. "(" .. table_concat(args, ", ") .. ")"
					break
				end
			end
		end
		if C > 1 then
			local rets = {}
			local isLocal = false
			for i = 0, C - 2 do
				if not regValues[A + i] then
					isLocal = true
					regValues[A + i] = true
					regContents[A + i] = nil
				end
				rets[#rets + 1] = getReg(A + i, insnData.ssaVersions and insnData.ssaVersions[A + i])
			end
			local prefix = isLocal and "local " or ""
			return prefix .. table_concat(rets, ", ") .. " = " .. callStr
		else
			regContents[A] = nil
			return declReg(A) .. callStr
		end
	elseif n == "RETURN" then
		local rets = {}
		for i = 0, B - 2 do
			rets[#rets + 1] = getReg(A + i, insnData.ssaVersions and insnData.ssaVersions[A + i])
		end
		return "return " .. table_concat(rets, ", ")
	elseif n == "JUMP" or n == "JUMPBACK" then
		return nil
	elseif n == "JUMPIF" then
		return nil
	elseif n == "JUMPIFNOT" then
		return nil
	elseif n == "JUMPIFEQ" or n == "JUMPIFNOTEQ" or n == "JUMPIFLE" or n == "JUMPIFLT" or n == "JUMPIFNOTLE" or n == "JUMPIFNOTLT" then
		return nil
	elseif n == "ADD" or n == "SUB" or n == "MUL" or n == "DIV" or n == "MOD" or n == "POW" then
		local op = arithOpSymbols[n]
		if insnData.foldedConstant then
			if regValues[A] then
				return declRegNew(A) .. tostring(insnData.foldedConstant)
			end
			return declReg(A) .. tostring(insnData.foldedConstant)
		end
		if regValues[A] then
			return declRegNew(A) .. getReg(B, insnData.ssaVersions and insnData.ssaVersions[B]) .. " " .. op .. " " .. getReg(C, insnData.ssaVersions and insnData.ssaVersions[C])
		end
		return declReg(A) .. getReg(B) .. " " .. op .. " " .. getReg(C)
	elseif n == "ADDK" or n == "SUBK" or n == "MULK" or n == "DIVK" or n == "MODK" or n == "POWK" then
		local op = arithOpSymbols[n:sub(1, -2)]
		local num = resolveConstNumber(proto and proto.constants, C)
		if num ~= nil then
			if regValues[A] then
				return declRegNew(A) .. getReg(B) .. " " .. op .. " " .. tostring(num)
			end
			return declReg(A) .. getReg(B) .. " " .. op .. " " .. tostring(num)
		else
			if regValues[A] then
				return declRegNew(A) .. getReg(B) .. " " .. op .. " nil  -- invalid constant"
			end
			return declReg(A) .. getReg(B) .. " " .. op .. " nil  -- invalid constant"
		end
	elseif n == "AND" or n == "OR" then
		local op = n:lower()
		if regValues[A] then
			return declRegNew(A) .. getReg(B) .. " " .. op .. " " .. getReg(C)
		end
		return declReg(A) .. getReg(B) .. " " .. op .. " " .. getReg(C)
	elseif n == "ANDK" or n == "ORK" then
		local op = n:sub(1, -2):lower()
		local const = formatConstLiteral(proto and proto.constants, C)
		if const then
			if regValues[A] then
				return declRegNew(A) .. getReg(B, insnData.ssaVersions and insnData.ssaVersions[B]) .. " " .. op .. " " .. const
			end
			return declReg(A) .. getReg(B, insnData.ssaVersions and insnData.ssaVersions[B]) .. " " .. op .. " " .. const
		else
			if regValues[A] then
				return declRegNew(A) .. getReg(B, insnData.ssaVersions and insnData.ssaVersions[B]) .. " " .. op .. " nil  -- invalid constant"
			end
			return declReg(A) .. getReg(B, insnData.ssaVersions and insnData.ssaVersions[B]) .. " " .. op .. " nil  -- invalid constant"
		end
	elseif n == "CONCAT" then
		if regValues[A] then
			return declRegNew(A) .. getReg(B, insnData.ssaVersions and insnData.ssaVersions[B]) .. " .. " .. getReg(C, insnData.ssaVersions and insnData.ssaVersions[C])
		end
		return declReg(A) .. getReg(B, insnData.ssaVersions and insnData.ssaVersions[B]) .. " .. " .. getReg(C, insnData.ssaVersions and insnData.ssaVersions[C])
	elseif n == "NOT" then
		if regValues[A] then
			return declRegNew(A) .. "not " .. getReg(B, insnData.ssaVersions and insnData.ssaVersions[B])
		end
		return declReg(A) .. "not " .. getReg(B, insnData.ssaVersions and insnData.ssaVersions[B])
	elseif n == "MINUS" then
		if regValues[A] then
			return declRegNew(A) .. "-" .. getReg(B, insnData.ssaVersions and insnData.ssaVersions[B])
		end
		return declReg(A) .. "-" .. getReg(B, insnData.ssaVersions and insnData.ssaVersions[B])
	elseif n == "LENGTH" then
		if regValues[A] then
			return declRegNew(A) .. "#" .. getReg(B, insnData.ssaVersions and insnData.ssaVersions[B])
		end
		return declReg(A) .. "#" .. getReg(B, insnData.ssaVersions and insnData.ssaVersions[B])
	elseif n == "NEWTABLE" then
		if regValues[A] then
			return declRegNew(A) .. "{}"
		end
		return declReg(A) .. "{}"
	elseif n == "DUPTABLE" then
		local constEntry = proto and proto.constants and proto.constants[D + 1]
		if constEntry and (constEntry.type == "table+k" or constEntry.type == "table") then
			local items = {}
			if constEntry.type == "table+k" then
				for _, pair in ipairs(constEntry.value) do
					local key = pair.key and pair.key.value
					local val = pair.value and pair.value.value
					if key and val then
						if type(key) == "string" and isValidIdentifier(key) then
							items[#items + 1] = key .. " = " .. formatValue(val)
						else
							items[#items + 1] = "[" .. formatValue(key) .. "] = " .. formatValue(val)
						end
					end
				end
			end
			if #items > 0 then
				if regValues[A] then
					return declRegNew(A) .. "{" .. table_concat(items, ", ") .. "}"
				end
				return declReg(A) .. "{" .. table_concat(items, ", ") .. "}"
			end
		end
		if regValues[A] then
			return declRegNew(A) .. "{}"
		end
		return declReg(A) .. "{}"
	elseif n == "TABLELITERAL" then
		local values = insn.values or {}
		local valueStrs = {}
		local declLines = {}
		for _, v in ipairs(values) do
			if not regValues[v] then
				regValues[v] = true
				declLines[#declLines + 1] = "local " .. getReg(v, insnData.ssaVersions and insnData.ssaVersions[v]) .. " = nil"
			end
			valueStrs[#valueStrs + 1] = getReg(v, insnData.ssaVersions and insnData.ssaVersions[v])
		end
		local tableStr
		if regValues[A] then
			tableStr = declRegNew(A) .. "{" .. table_concat(valueStrs, ", ") .. "}"
		else
			tableStr = declReg(A) .. "{" .. table_concat(valueStrs, ", ") .. "}"
		end
		if #declLines > 0 then
			return table_concat(declLines, "\n") .. "\n" .. tableStr
		end
		return tableStr
	elseif n == "SETLIST" then
		local values = {}
		local index = auxWord
		local declLines = {}
		for i = 0, C - 2 do
			local srcReg = B + i
			if not regValues[srcReg] then
				regValues[srcReg] = true
				declLines[#declLines + 1] = "local " .. getReg(srcReg, insnData.ssaVersions and insnData.ssaVersions[srcReg]) .. " = nil"
			end
			values[#values + 1] = getReg(srcReg, insnData.ssaVersions and insnData.ssaVersions[srcReg])
		end
		local tableStr
		if regValues[A] then
			tableStr = declRegNew(A) .. "{" .. table_concat(values, ", ") .. "}"
		else
			tableStr = declReg(A) .. "{" .. table_concat(values, ", ") .. "}"
		end
		if #declLines > 0 then
			return table_concat(declLines, "\n") .. "\n" .. tableStr
		end
		return tableStr
	elseif n == "FORNPREP" or n == "FORNLOOP" or n == "FORGPREP" or n == "FORGPREP_INEXT" or n == "FORGPREP_NEXT" or n == "FORGLOOP" then
		return nil
	elseif n == "GETVARARGS" then
		local args = {}
		for i = 0, B - 1 do
			args[#args + 1] = getReg(A + i, insnData.ssaVersions and insnData.ssaVersions[A + i])
		end
		if regValues[A] then
			return declRegNew(A) .. "{...}"
		end
		return declReg(A) .. "{...}"
	elseif n == "DUPCLOSURE" then
		local childProto = decoded and decoded.protos and decoded.protos[D + 1]
		local protoName = childProto and childProto.name or ("function_" .. tostring(D))
		local existingName = regNames[A]
		if not Config.conservativeRegisters and existingName and existingName ~= "r" .. tostring(A) and not existingName:match("^r%d+_%d+$") then
			local baseName = "r" .. tostring(A)
			local counter = 0
			local newName = baseName
			while regNames._usedNames[newName] do
				counter = counter + 1
				newName = baseName .. counter
			end
			regNames[A] = newName
			regNames._usedNames[newName] = true
			regValues[newName] = true
			return "local " .. newName .. " = function " .. protoName .. "() end"
		end
		if regValues[A] then
			return declRegNew(A) .. "function " .. protoName .. "() end"
		end
		return declReg(A) .. "function " .. protoName .. "() end"
	elseif n == "CLOSEUPVALS" then
		return nil
	elseif n == "IDIV" then
		if regValues[A] then
			return declRegNew(A) .. getReg(B) .. " // " .. getReg(C)
		end
		return declReg(A) .. getReg(B) .. " // " .. getReg(C)
	elseif n == "IDIVK" then
		local num = resolveConstNumber(proto and proto.constants, C)
		if num ~= nil then
			if regValues[A] then
				return declRegNew(A) .. getReg(B) .. " // " .. tostring(num)
			end
			return declReg(A) .. getReg(B) .. " // " .. tostring(num)
		else
			if regValues[A] then
				return declRegNew(A) .. getReg(B) .. " // nil  -- invalid constant"
			end
			return declReg(A) .. getReg(B) .. " // nil  -- invalid constant"
		end
	elseif n == "SUBRK" or n == "DIVRK" then
		local op = arithOpSymbols[n:sub(1, -3)]
		local num = resolveConstNumber(proto and proto.constants, B)
		if num ~= nil then
			if regValues[A] then
				return declRegNew(A) .. tostring(num) .. " " .. op .. " " .. getReg(C)
			end
			return declReg(A) .. tostring(num) .. " " .. op .. " " .. getReg(C)
		else
			if regValues[A] then
				return declRegNew(A) .. "nil " .. op .. " " .. getReg(C) .. "  -- invalid constant"
			end
			return declReg(A) .. "nil " .. op .. " " .. getReg(C) .. "  -- invalid constant"
		end
	elseif n == "JUMPX" then
		return nil
	elseif n == "JUMPXEQKNIL" then
		local notFlag = bit_rshift(auxWord, 31)
		local cond = notFlag and "==" or "~="
		return "if " .. getReg(A) .. " " .. cond .. " nil then"
	elseif n == "JUMPXEQKB" then
		local boolVal = bit_band(auxWord, 0x1)
		local notFlag = bit_rshift(auxWord, 31)
		local cond = notFlag and "~=" or "=="
		local val = boolVal == 1 and "true" or "false"
		return "if " .. getReg(A) .. " " .. cond .. " " .. val .. " then"
	elseif n == "JUMPXEQKN" then
		local idx = bit_band(auxWord, 0x00FFFFFF)
		local notFlag = bit_rshift(auxWord, 31)
		local cond = notFlag and "~=" or "=="
		local num = resolveConstNumber(proto and proto.constants, idx)
		local const = num ~= nil and tostring(num) or ("K[" .. tostring(idx) .. "]")
		return "if " .. getReg(A) .. " " .. cond .. " " .. const .. " then"
	elseif n == "JUMPXEQKS" then
		local idx = bit_band(auxWord, 0x00FFFFFF)
		local notFlag = bit_rshift(auxWord, 31)
		local cond = notFlag and "~=" or "=="
		local s = resolveConstString(proto and proto.constants, idx)
		local const = s and string_format("%q", s) or ("K[" .. tostring(idx) .. "]")
		return "if " .. getReg(A) .. " " .. cond .. " " .. const .. " then"
	elseif n == "FASTCALL" then
		return nil
	elseif n == "FASTCALL1" then
		return nil
	elseif n == "FASTCALL2" then
		return nil
	elseif n == "FASTCALL2K" then
		return nil
	elseif n == "FASTCALL3" then
		return nil
	elseif n == "FASTPCALL" then
		return nil
	elseif n == "LOADKX" then
		local s = resolveConstString(proto and proto.constants, auxWord)
		local val = s and string_format("%q", s) or ("K[" .. tostring(auxWord) .. "]")
		if regValues[A] then
			return declRegNew(A) .. val
		end
		return declReg(A) .. val
	elseif n == "CAPTURE" then
		return nil
	elseif n == "COVERAGE" then
		return nil
	elseif n == "GETUDATAKS" then
		local kv = bit_band(auxWord, 0xFFFF)
		local s = resolveConstString(proto and proto.constants, kv)
		local access = s and formatFieldAccess(getReg(B), s) or (getReg(B) .. "[K[" .. tostring(kv) .. "]]")
		if regValues[A] then
			return declRegNew(A) .. access
		end
		return declReg(A) .. access
	elseif n == "SETUDATAKS" then
		local kv = bit_band(auxWord, 0xFFFF)
		local s = resolveConstString(proto and proto.constants, kv)
		local access = s and formatFieldAccess(getReg(B), s) or (getReg(B) .. "[K[" .. tostring(kv) .. "]]")
		return access .. " = " .. getReg(A)
	elseif n == "NAMECALLUDATA" then
		local kv = bit_band(auxWord, 0xFFFF)
		local s = resolveConstString(proto and proto.constants, kv)
		local key = s and string_format("%q", s) or ("K[" .. tostring(kv) .. "]")
		local prefix = ""
		if not regValues[A] or not regValues[A+1] then
			prefix = "local "
			regValues[A] = true
			regValues[A+1] = true
		end
		return prefix .. getReg(A) .. ", " .. getReg(A + 1) .. " = " .. getReg(B) .. ":" .. key .. ", " .. getReg(B)
	elseif n == "NEWCLASSMEMBER" then
		local s = resolveConstString(proto and proto.constants, auxWord)
		if s and isValidIdentifier(s) then
			return getReg(A) .. "." .. s .. " = " .. getReg(C)
		else
			local key = s and string_format("%q", s) or ("K[" .. tostring(auxWord) .. "]")
			return getReg(A) .. "[" .. key .. "] = " .. getReg(C)
		end
	elseif n == "CALLFB" then
		local args = {}
		for i = 1, B - 1 do
			args[#args + 1] = getReg(A + i)
		end
		local callStr = getReg(A) .. "(" .. table_concat(args, ", ") .. ")"
		if C > 1 then
			local rets = {}
			local isLocal = false
			for i = 0, C - 2 do
				if not regValues[A + i] then
					isLocal = true
					regValues[A + i] = true
				end
				rets[#rets + 1] = getReg(A + i)
			end
			local prefix = isLocal and "local " or ""
			return prefix .. table_concat(rets, ", ") .. " = " .. callStr
		else
			return callStr
		end
	elseif n == "CMPPROTO" then
		return nil
	elseif n == "PREPVARARGS" then
		return nil
	elseif n == "NATIVECALL" then
		return nil
	end
	return "-- VELOX_UNSUPPORTED_OPCODE: " .. tostring(n) .. " (not implemented)"
end
local function parseConstants(bytecode, pos, strings, limit)
    addDebugCommentf("parseConstants: Starting at position %d", pos)
    local constants = {}
    local boundary = math.min(tonumber(limit) or #bytecode, #bytecode)

    local function canRead(at, byteCount)
        return type(at) == "number" and at >= 0 and byteCount >= 0 and at + byteCount <= boundary
    end
    local function readBoundedU8(at)
        if not canRead(at, 1) then return nil, at end
        return readU8(bytecode, at), at + 1
    end
    local function readBoundedU32(at)
        if not canRead(at, 4) then return nil, at end
        return readU32(bytecode, at), at + 4
    end
    local function readBoundedI32(at)
        if not canRead(at, 4) then return nil, at end
        return readI32(bytecode, at), at + 4
    end
    local function readBoundedF32(at)
        if not canRead(at, 4) then return nil, at end
        return readF32(bytecode, at), at + 4
    end
    local function readBoundedF64(at)
        if not canRead(at, 8) then return nil, at end
        return readF64(bytecode, at), at + 8
    end
    local function readBoundedVarInt(at)
        local result = 0
        local shift = 0
        for byteIndex = 1, 5 do
            if not canRead(at, 1) then return nil, at end
            local byte = readU8(bytecode, at)
            at = at + 1
            if byteIndex == 5 and bit_band(byte, 0xF0) ~= 0 then
                return nil, at
            end
            result = result + bit_band(byte, 0x7F) * (2 ^ shift)
            if bit_band(byte, 0x80) == 0 then
                return result, at
            end
            shift = shift + 7
        end
        return nil, at
    end
    local function readBoundedVarInt64(at)
        local result = 0
        local shift = 0
        for byteIndex = 1, 10 do
            if not canRead(at, 1) then return nil, at end
            local byte = readU8(bytecode, at)
            at = at + 1
            if byteIndex == 10 and bit_band(byte, 0xFE) ~= 0 then
                return nil, at
            end
            result = result + bit_band(byte, 0x7F) * (2 ^ shift)
            if bit_band(byte, 0x80) == 0 then
                return result, at
            end
            shift = shift + 7
        end
        return nil, at
    end
    local function fail(message, at)
        parserPrint("Failed to parse constant data:", message, "at", at)
        addDebugCommentf("parseConstants: Failed: %s at position %d", tostring(message), at)
        return nil, at, tostring(message)
    end

    local count, newPos = readBoundedVarInt(pos)
    if count == nil then
        return fail("constant count is truncated or crosses the prototype boundary", pos)
    end
    pos = newPos
    if count > (boundary - pos) then
        return fail("constant count exceeds the remaining prototype bytes", pos)
    end
    addDebugCommentf("parseConstants: Constant count = %d", count)

    for i = 1, count do
        if i % 256 == 0 then cooperativeCheckpoint() end
        local constType = readBoundedU8(pos)
        if constType == nil then
            return fail("constant type is truncated", pos)
        end
        pos = pos + 1
        addDebugCommentf("parseConstants: Constant %d: type=%d", i, constType)

        if constType == 0 then
            constants[i] = Constant.new("nil", nil)
            addDebugCommentf("parseConstants: Constant %d = nil", i)
        elseif constType == 1 then
            local val = readBoundedU8(pos)
            if val == nil then return fail("boolean value is truncated", pos) end
            pos = pos + 1
            constants[i] = Constant.new("boolean", val ~= 0)
            addDebugCommentf("parseConstants: Constant %d = boolean(%s)", i, tostring(val ~= 0))
        elseif constType == 2 then
            local value = readBoundedF64(pos)
            if value == nil then return fail("number constant is truncated", pos) end
            pos = pos + 8
            constants[i] = Constant.new("number", value)
            addDebugCommentf("parseConstants: Constant %d = number(%s)", i, tostring(value))
        elseif constType == 3 then
            local strIdx, nextPos = readBoundedVarInt(pos)
            if strIdx == nil then return fail("string index is truncated", pos) end
            pos = nextPos
            constants[i] = Constant.new("string", strings[strIdx] or "")
            addDebugCommentf("parseConstants: Constant %d = string(%q) [idx=%d]", i, strings[strIdx] or "", strIdx)
        elseif constType == 4 then
            local importId = readBoundedU32(pos)
            if importId == nil then return fail("import id is truncated", pos) end
            pos = pos + 4
            local partCount = bit32.rshift(importId, 30)
            local parts = {}
            for j = 1, partCount do
                local shift = 30 - j * 10
                local shifted = bit32.band(bit32.rshift(importId, shift), 1023)
                local ref = constants[shifted + 1]
                parts[j] = ref and ref.value or ""
            end
            local importPath = table.concat(parts, ".")
            constants[i] = Constant.new("import", importPath)
            addDebugCommentf("parseConstants: Constant %d = import(%s)", i, importPath)
            if partCount >= 1 and type(parts[1]) == "string" then
                addBuiltin(parts[1])
            end
        elseif constType == 5 then
            local keyCount, nextPos = readBoundedVarInt(pos)
            if keyCount == nil then return fail("table key count is truncated", pos) end
            pos = nextPos
            if keyCount > (boundary - pos) then
                return fail("table key count exceeds remaining prototype bytes", pos)
            end
            local keys = {}
            for k = 1, keyCount do
                local keyIdx
                keyIdx, nextPos = readBoundedVarInt(pos)
                if keyIdx == nil then return fail("table key index is truncated", pos) end
                pos = nextPos
                keys[k] = constants[keyIdx + 1]
            end
            constants[i] = Constant.new("table", keys)
            addDebugCommentf("parseConstants: Constant %d = table with %d keys", i, keyCount)
        elseif constType == 6 then
            local closureIdx, nextPos = readBoundedVarInt(pos)
            if closureIdx == nil then return fail("closure index is truncated", pos) end
            pos = nextPos
            constants[i] = Constant.new("closure", closureIdx)
            addDebugCommentf("parseConstants: Constant %d = closure(proto=%d)", i, closureIdx)
        elseif constType == 7 then
            local x = readBoundedF32(pos)
            if x == nil then return fail("vector x component is truncated", pos) end
            pos = pos + 4
            local y = readBoundedF32(pos)
            if y == nil then return fail("vector y component is truncated", pos) end
            pos = pos + 4
            local z = readBoundedF32(pos)
            if z == nil then return fail("vector z component is truncated", pos) end
            pos = pos + 4
            local w = readBoundedF32(pos)
            if w == nil then return fail("vector w component is truncated", pos) end
            pos = pos + 4
            constants[i] = Constant.new("vector", {x, y, z, w})
            addDebugCommentf("parseConstants: Constant %d = vector(%s, %s, %s, %s)", i, tostring(x), tostring(y), tostring(z), tostring(w))
        elseif constType == 8 then
            local keyCount, nextPos = readBoundedVarInt(pos)
            if keyCount == nil then return fail("table-with-constants key count is truncated", pos) end
            pos = nextPos
            if keyCount > math.floor((boundary - pos) / 5) then
                return fail("table-with-constants key count exceeds remaining prototype bytes", pos)
            end
            local pairs_ = {}
            for k = 1, keyCount do
                local keyIdx
                keyIdx, nextPos = readBoundedVarInt(pos)
                if keyIdx == nil then return fail("table-with-constants key index is truncated", pos) end
                pos = nextPos
                local constantIdx = readBoundedI32(pos)
                if constantIdx == nil then return fail("table-with-constants value index is truncated", pos) end
                pos = pos + 4
                pairs_[k] = {
                    key = constants[keyIdx + 1],
                    value = constantIdx >= 0 and constants[constantIdx + 1] or nil,
                }
            end
            constants[i] = Constant.new("table+k", pairs_)
            addDebugCommentf("parseConstants: Constant %d = table+k with %d pairs", i, keyCount)
        elseif constType == 9 then
            local isNegative = readBoundedU8(pos)
            if isNegative == nil then return fail("integer sign is truncated", pos) end
            pos = pos + 1
            local magnitude, nextPos = readBoundedVarInt64(pos)
            if magnitude == nil then return fail("integer magnitude is truncated", pos) end
            pos = nextPos
            local value = isNegative ~= 0 and -magnitude or magnitude
            constants[i] = Constant.new("integer", value)
            constants[i].isNegative = isNegative ~= 0
            addDebugCommentf("parseConstants: Constant %d = integer(%s)", i, tostring(value))
        elseif constType == 10 then

            local classNameIdx, nextPos = readBoundedVarInt(pos)
            if classNameIdx == nil then return fail("class shape name index is truncated", pos) end
            pos = nextPos
            local privateInstanceCount = readBoundedU8(pos)
            if privateInstanceCount == nil then return fail("class shape private-instance count is truncated", pos) end
            pos = pos + 1
            local privateStaticCount = readBoundedU8(pos)
            if privateStaticCount == nil then return fail("class shape private-static count is truncated", pos) end
            pos = pos + 1
            local propertyCount
            propertyCount, nextPos = readBoundedVarInt(pos)
            if propertyCount == nil then return fail("class shape property count is truncated", pos) end
            pos = nextPos
            local methodCount
            methodCount, nextPos = readBoundedVarInt(pos)
            if methodCount == nil then return fail("class shape method count is truncated", pos) end
            pos = nextPos
            if propertyCount < privateInstanceCount or methodCount < privateStaticCount then
                return fail("class shape private-member counts exceed total member counts", pos)
            end

            local publicPropertyCount = propertyCount - privateInstanceCount
            local publicMethodCount = methodCount - privateStaticCount
            if publicPropertyCount + publicMethodCount > (boundary - pos) then
                return fail("class shape public member names exceed remaining prototype bytes", pos)
            end
            local propertyIndices = {}
            for k = 1, publicPropertyCount do
                local memberIdx
                memberIdx, nextPos = readBoundedVarInt(pos)
                if memberIdx == nil then return fail("class shape property index is truncated", pos) end
                pos = nextPos
                propertyIndices[k] = memberIdx
            end
            local methodIndices = {}
            for k = 1, publicMethodCount do
                local memberIdx
                memberIdx, nextPos = readBoundedVarInt(pos)
                if memberIdx == nil then return fail("class shape method index is truncated", pos) end
                pos = nextPos
                methodIndices[k] = memberIdx
            end
            local classConst = Constant.new("class", nil)
            classConst.classNameIndex = classNameIdx
            classConst.propertyIndices = propertyIndices
            classConst.methodIndices = methodIndices
            classConst.numPrivateInstanceProps = privateInstanceCount
            classConst.numPrivateStaticProps = privateStaticCount
            classConst.totalPropertyCount = propertyCount
            classConst.totalMethodCount = methodCount
            constants[i] = classConst
            addDebugCommentf("parseConstants: Constant %d = class shape with %d public properties, %d public methods, %d private instance properties, %d private static members", i, publicPropertyCount, publicMethodCount, privateInstanceCount, privateStaticCount)
        elseif constType == 11 then
            local x = readBoundedF64(pos)
            local y = readBoundedF64(pos + 8)
            local z = readBoundedF64(pos + 16)
            local w = readBoundedF64(pos + 24)
            if x == nil or y == nil or z == nil or w == nil then
                return fail("double-precision vector is truncated", pos)
            end
            pos = pos + 32
            constants[i] = Constant.new("vector", {x, y, z, w})
            constants[i].doublePrecision = true
            addDebugCommentf("parseConstants: Constant %d = double vector(%s, %s, %s, %s)", i, tostring(x), tostring(y), tostring(z), tostring(w))
        else
            return fail("unsupported constant type " .. tostring(constType), pos - 1)
        end
    end

    for constantIndex, classConst in ipairs(constants) do
        if classConst and classConst.type == "class" then
            local className = constants[(classConst.classNameIndex or -1) + 1]
            if not className or className.type ~= "string" then
                return fail("class shape name does not reference a string constant", pos)
            end
            classConst.className = className
            local properties = {}
            for index, memberIndex in ipairs(classConst.propertyIndices or {}) do
                local member = constants[memberIndex + 1]
                if not member or member.type ~= "string" then
                    return fail("class shape property name does not reference a string constant", pos)
                end
                properties[index] = member
            end
            local methods = {}
            for index, memberIndex in ipairs(classConst.methodIndices or {}) do
                local member = constants[memberIndex + 1]
                if not member or member.type ~= "string" then
                    return fail("class shape method name does not reference a string constant", pos)
                end
                methods[index] = member
            end
            classConst.properties = properties
            classConst.methods = methods
            classConst.classNameIndex = nil
            classConst.propertyIndices = nil
            classConst.methodIndices = nil
            addDebugCommentf("parseConstants: Resolved class shape constant %d", constantIndex)
        end
    end

    addDebugCommentf("parseConstants: Completed parsing %d constants, new position = %d", count, pos)
    return constants, pos
end
local function parseProto(bytecode, pos, strings, protoIndex, typesVersion, version, deserializer, encodingKey, protoBoundary)
    addDebugCommentf("parseProto: Parsing proto %d at position %d", protoIndex, pos)
    local startPos = pos
    local parseStage = "prototype size"
    local protoSize, protoBodyStart, protoEnd
    if version >= 12 then
        protoSize, pos = readVarInt(bytecode, pos)
        if protoSize == nil or protoSize < 5 then
            addDebugCommentf("parseProto: Proto %d has an invalid serialized size", protoIndex)
            return nil, pos, parseStage
        end
        protoBodyStart = pos
        protoEnd = protoBodyStart + protoSize
        if protoEnd < protoBodyStart or protoEnd > #bytecode then
            addDebugCommentf("parseProto: Proto %d declared size exceeds bytecode length", protoIndex)
            return nil, pos, parseStage
        end
        if protoBoundary ~= nil and protoEnd ~= protoBoundary then
            addDebugCommentf("parseProto: Proto %d declared size disagrees with scanned boundary", protoIndex)
            return nil, pos, "prototype boundary"
        end
    end

    parseStage = "prototype header"
    local boundary = protoEnd or tonumber(protoBoundary) or #bytecode
    if boundary < pos or boundary > #bytecode then
        return nil, pos, "prototype boundary"
    end
    local function canRead(at, byteCount)
        return type(at) == "number" and at >= 0 and byteCount >= 0 and at + byteCount <= boundary
    end
    local function readProtoU8(at)
        if not canRead(at, 1) then return nil, at end
        return readU8(bytecode, at), at + 1
    end
    local function readProtoU32(at)
        if not canRead(at, 4) then return nil, at end
        return readU32(bytecode, at), at + 4
    end
    local function readProtoI32(at)
        if not canRead(at, 4) then return nil, at end
        return readI32(bytecode, at), at + 4
    end
    local function readProtoVarInt(at)
        local result = 0
        local shift = 0
        for byteIndex = 1, 5 do
            if not canRead(at, 1) then return nil, at end
            local byte = readU8(bytecode, at)
            at = at + 1
            if byteIndex == 5 and bit_band(byte, 0xF0) ~= 0 then
                return nil, at
            end
            result = result + bit_band(byte, 0x7F) * (2 ^ shift)
            if bit_band(byte, 0x80) == 0 then
                return result, at
            end
            shift = shift + 7
        end
        return nil, at
    end
    local function readProtoVarInt64(at)
        for byteIndex = 1, 10 do
            if not canRead(at, 1) then return nil, at end
            local byte = readU8(bytecode, at)
            at = at + 1
            if byteIndex == 10 and bit_band(byte, 0xFE) ~= 0 then
                return nil, at
            end
            if bit_band(byte, 0x80) == 0 then
                return true, at
            end
        end
        return nil, at
    end

    local proto = Proto.new(protoIndex)
    proto.maxStackSize = readProtoU8(pos)
    if proto.maxStackSize == nil then parserPrint("Failed to read maxStackSize at", pos); return nil, pos, parseStage end
    pos = pos + 1
    addDebugCommentf("parseProto: Proto %d - maxStackSize=%d", protoIndex, proto.maxStackSize)
    proto.parameterCount = readProtoU8(pos)
    if proto.parameterCount == nil then parserPrint("Failed to read parameterCount at", pos); return nil, pos, parseStage end
    pos = pos + 1
    addDebugCommentf("parseProto: Proto %d - parameterCount=%d", protoIndex, proto.parameterCount)
    proto.upvalueCount = readProtoU8(pos)
    if proto.upvalueCount == nil then parserPrint("Failed to read upvalueCount at", pos); return nil, pos, parseStage end
    pos = pos + 1
    addDebugCommentf("parseProto: Proto %d - upvalueCount=%d", protoIndex, proto.upvalueCount)
    local isVararg = readProtoU8(pos)
    if isVararg == nil then parserPrint("Failed to read isVararg at", pos); return nil, pos, parseStage end
    proto.isVararg = isVararg == 1
    pos = pos + 1
    addDebugCommentf("parseProto: Proto %d - isVararg=%s", protoIndex, tostring(proto.isVararg))

    if version >= 4 then
        parseStage = "type metadata"
        local flags = readProtoU8(pos)
        if flags == nil then parserPrint("Failed to read flags at", pos); return nil, pos, parseStage end
        pos = pos + 1
        proto.typeFlags = flags
        addDebugCommentf("parseProto: Proto %d - typeFlags=0x%02X", protoIndex, flags)
        local typeSize, nextPos = readProtoVarInt(pos)
        if typeSize == nil then parserPrint("Failed to read typeSize at", pos); return nil, pos, parseStage end
        pos = nextPos
        if not canRead(pos, typeSize) then
            addDebugCommentf("parseProto: Proto %d - type information crosses the prototype boundary", protoIndex)
            return nil, pos, parseStage
        end
        proto.typeSize = typeSize
        addDebugCommentf("parseProto: Proto %d - typeSize=%d", protoIndex, typeSize)
        pos = pos + typeSize
    end

    parseStage = "instruction stream"
    local insnCount, nextPos = readProtoVarInt(pos)
    if insnCount == nil then parserPrint("Failed to read insnCount at", pos); return nil, pos, parseStage end
    pos = nextPos
    if insnCount > math.floor((boundary - pos) / 4) then
        addDebugCommentf("parseProto: Proto %d - instruction count crosses the prototype boundary", protoIndex)
        return nil, pos, parseStage
    end
    proto.instructionCount = insnCount
    addDebugCommentf("parseProto: Proto %d - instructionCount=%d", protoIndex, insnCount)
    local wordsConsumed = 0
    local logicalIndex = 0
    while wordsConsumed < proto.instructionCount do
        if logicalIndex > 0 and logicalIndex % 256 == 0 then cooperativeCheckpoint() end
        local word = readProtoU32(pos)
        if word == nil then parserPrint("Failed to read instruction word at", pos); return nil, pos, parseStage end
        local insn, meta, words = decodeInstruction(word, encodingKey)
        if not meta then
            local warning = string.format(
                "Unknown opcode %d at word PC %d (byte offset %d); remaining instruction words were not decoded.",
                insn.opcode,
                wordsConsumed,
                pos
            )
            table_insert(proto.parseWarnings, warning)
            parserPrint("[Velox Decompiler] " .. warning)
            addDebugCommentf("parseProto: Proto %d - %s", protoIndex, warning)
            local remainingBytes = (proto.instructionCount - wordsConsumed) * 4
            if not canRead(pos, remainingBytes) then return nil, pos, parseStage end
            pos = pos + remainingBytes
            wordsConsumed = proto.instructionCount
            break
        end
        local auxWord = nil
        if meta.aux then
            auxWord = readProtoU32(pos + 4)
            if auxWord == nil then parserPrint("Failed to read aux word at", pos + 4); return nil, pos, parseStage end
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
            if wordsConsumed >= proto.instructionCount or not canRead(pos, 4) then
                addDebugCommentf("parseProto: Proto %d - instruction auxiliary word exceeds the declared instruction count", protoIndex)
                return nil, pos, parseStage
            end
            pos = pos + 4
            wordsConsumed = wordsConsumed + 1
        end
    end
    proto.logicalInstructionCount = logicalIndex
    addDebugCommentf("parseProto: Proto %d - Parsed %d logical instructions", protoIndex, logicalIndex)

    parseStage = "constant table"
    local constants, constantsPos, constantsError = parseConstants(bytecode, pos, strings, boundary)
    if not constants or constantsPos == nil then
        parserPrint("Failed to parse constants at", pos, constantsError or "unknown constant error")
        return nil, constantsPos or pos, "constant table: " .. tostring(constantsError or "parse failed")
    end
    pos = constantsPos
    for _, const in ipairs(constants) do
        table.insert(proto.constants, const)
    end
    addDebugCommentf("parseProto: Proto %d - Parsed %d constants", protoIndex, #constants)

    parseStage = "child prototypes"
    local childCount
    childCount, nextPos = readProtoVarInt(pos)
    if childCount == nil then parserPrint("Failed to read childCount at", pos); return nil, pos, parseStage end
    pos = nextPos
    if childCount > (boundary - pos) then
        addDebugCommentf("parseProto: Proto %d - child count exceeds remaining prototype bytes", protoIndex)
        return nil, pos, parseStage
    end
    proto.childCount = childCount
    addDebugCommentf("parseProto: Proto %d - childCount=%d", protoIndex, childCount)
    for k = 1, proto.childCount do
        local childId
        childId, nextPos = readProtoVarInt(pos)
        if childId == nil then parserPrint("Failed to read childId at", pos); return nil, pos, parseStage end
        pos = nextPos
        table.insert(proto.children, childId)
        addDebugCommentf("parseProto: Proto %d - Child %d: protoId=%d", protoIndex, k, childId)
    end

    parseStage = "debug metadata"
    local lineDefined
    lineDefined, nextPos = readProtoVarInt(pos)
    if lineDefined == nil then parserPrint("Failed to read lineDefined at", pos); return nil, pos, parseStage end
    pos = nextPos
    proto.lineDefined = lineDefined
    addDebugCommentf("parseProto: Proto %d - lineDefined=%d", protoIndex, lineDefined)
    proto.lastLineDefined = 0

    local nameIdx
    nameIdx, nextPos = readProtoVarInt(pos)
    if nameIdx == nil then parserPrint("Failed to read nameIdx at", pos); return nil, pos, parseStage end
    pos = nextPos
    proto.name = nameIdx ~= 0 and strings[nameIdx] or nil
    addDebugCommentf("parseProto: Proto %d - name=%s", protoIndex, tostring(proto.name))

    parseStage = "line information"
    local hasLineInfo = readProtoU8(pos)
    if hasLineInfo == nil then parserPrint("Failed to read hasLineInfo at", pos); return nil, pos, parseStage end
    pos = pos + 1
    proto.hasLineInfo = hasLineInfo == 1
    addDebugCommentf("parseProto: Proto %d - hasLineInfo=%s", protoIndex, tostring(proto.hasLineInfo))
    if proto.hasLineInfo then
        local lineGapLog2 = readProtoU8(pos)
        if lineGapLog2 == nil or lineGapLog2 > 24 then
            addDebugCommentf("parseProto: Proto %d - invalid line-info span exponent %s", protoIndex, tostring(lineGapLog2))
            return nil, pos, parseStage
        end
        pos = pos + 1
        local intervals = insnCount > 0 and (bit_rshift(insnCount - 1, lineGapLog2) + 1) or 0
        local minimumLineBytes = insnCount + intervals * 4
        if not canRead(pos, minimumLineBytes) then
            addDebugCommentf("parseProto: Proto %d - line information crosses the prototype boundary", protoIndex)
            return nil, pos, parseStage
        end
        local lineInfo = {}
        for pc = 1, insnCount do
            local delta = readProtoU8(pos)
            if delta == nil then return nil, pos, parseStage end
            pos = pos + 1
            local last = pc > 1 and lineInfo[pc - 1] or 0
            lineInfo[pc] = bit_band(last + delta, 0xFF)
        end
        addDebugCommentf("parseProto: Proto %d - Parsed line info for %d instructions", protoIndex, insnCount)
        local absLineInfo = {}
        local lastLine = 0
        for k = 1, intervals do
            local delta = readProtoI32(pos)
            if delta == nil then return nil, pos, parseStage end
            pos = pos + 4
            lastLine = lastLine + delta
            absLineInfo[k] = lastLine
        end
        addDebugCommentf("parseProto: Proto %d - Parsed %d line intervals", protoIndex, intervals)
        local lineDefinedArr = {}
        for wordPc = 1, insnCount do
            local intervalIndex = bit_rshift(wordPc - 1, lineGapLog2) + 1
            if not absLineInfo[intervalIndex] then return nil, pos, parseStage end
            lineDefinedArr[wordPc] = absLineInfo[intervalIndex] + lineInfo[wordPc]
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

    parseStage = "debug locals and upvalues"
    local hasDebugInfo = readProtoU8(pos)
    if hasDebugInfo == nil then parserPrint("Failed to read hasDebugInfo at", pos); return nil, pos, parseStage end
    pos = pos + 1
    proto.hasDebugInfo = hasDebugInfo == 1
    addDebugCommentf("parseProto: Proto %d - hasDebugInfo=%s", protoIndex, tostring(proto.hasDebugInfo))
    if proto.hasDebugInfo then
        local localCount
        localCount, nextPos = readProtoVarInt(pos)
        if localCount == nil then return nil, pos, parseStage end
        pos = nextPos
        if localCount > math.floor((boundary - pos) / 4) then return nil, pos, parseStage end
        addDebugCommentf("parseProto: Proto %d - localCount=%d", protoIndex, localCount)
        for k = 1, localCount do
            local localNameIdx, localNextPos = readProtoVarInt(pos)
            if localNameIdx == nil then return nil, pos, parseStage end
            pos = localNextPos
            local startPc
            startPc, localNextPos = readProtoVarInt(pos)
            if startPc == nil then return nil, pos, parseStage end
            pos = localNextPos
            local endPc
            endPc, localNextPos = readProtoVarInt(pos)
            if endPc == nil then return nil, pos, parseStage end
            pos = localNextPos
            local reg = readProtoU8(pos)
            if reg == nil then return nil, pos, parseStage end
            pos = pos + 1
            local localName = localNameIdx ~= 0 and strings[localNameIdx] or nil
            local localObj = Local.new(reg, localName, startPc, endPc)
            table.insert(proto.locals, localObj)
            addDebugCommentf("parseProto: Proto %d - Local %d: name=%s, reg=%d, pc=%d-%d", protoIndex, k, tostring(localName), reg, startPc, endPc)
        end
        local upvalueCount
        upvalueCount, nextPos = readProtoVarInt(pos)
        if upvalueCount == nil then return nil, pos, parseStage end
        pos = nextPos
        if upvalueCount > (boundary - pos) then return nil, pos, parseStage end
        addDebugCommentf("parseProto: Proto %d - upvalueCount=%d", protoIndex, upvalueCount)
        for k = 1, upvalueCount do
            local upvalNameIdx
            upvalNameIdx, nextPos = readProtoVarInt(pos)
            if upvalNameIdx == nil then return nil, pos, parseStage end
            pos = nextPos
            local upvalName = upvalNameIdx ~= 0 and strings[upvalNameIdx] or nil
            local upvalObj = Upvalue.new(k - 1, upvalName)
            table.insert(proto.upvalues, upvalObj)
            addDebugCommentf("parseProto: Proto %d - Upvalue %d: name=%s", protoIndex, k, tostring(upvalName))
        end
    end

    if version >= 11 then
        parseStage = "feedback vector"
        local feedbackCount
        feedbackCount, nextPos = readProtoVarInt(pos)
        if feedbackCount == nil then return nil, pos, parseStage end
        pos = nextPos
        if feedbackCount > math.floor((boundary - pos) / 2) then return nil, pos, parseStage end
        proto.feedbackCount = feedbackCount
        addDebugCommentf("parseProto: Proto %d - feedbackCount=%d", protoIndex, feedbackCount)
        proto.feedback = {}
        for _ = 1, proto.feedbackCount do
            local slotType = readProtoU8(pos)
            if slotType == nil then return nil, pos, parseStage end
            pos = pos + 1
            local slotPc
            slotPc, nextPos = readProtoVarInt(pos)
            if slotPc == nil then return nil, pos, parseStage end
            pos = nextPos
            table.insert(proto.feedback, {type = slotType, pc = slotPc})
        end
    end

    if version >= 12 and bit_band(proto.typeFlags or 0, 0x08) ~= 0 then
        parseStage = "inlinable cost"
        if pos >= boundary then
            addDebugCommentf("parseProto: Proto %d - inlinable cost field is missing at the declared proto boundary", protoIndex)
            return nil, pos, parseStage
        end
        local costValid
        costValid, nextPos = readProtoVarInt64(pos)
        if costValid ~= true or nextPos > boundary then
            addDebugCommentf("parseProto: Proto %d - invalid or truncated inlinable cost field at byte offset %d", protoIndex, pos)
            return nil, pos, parseStage
        end
        proto.isInlinable = true
        pos = nextPos
    end

    if version < 12 and protoBoundary ~= nil and pos ~= protoBoundary then
        addDebugCommentf("parseProto: Proto %d consumed through byte %d but scanned boundary is %d", protoIndex, pos, protoBoundary)
        return nil, pos, "prototype boundary"
    end

    if version >= 12 then
        if pos > protoEnd then
            addDebugCommentf("parseProto: Proto %d overran declared size by %d bytes", protoIndex, pos - protoEnd)
            return nil, pos, parseStage
        end
        if pos < protoEnd then
            local skippedBytes = protoEnd - pos
            proto.opaqueTrailingBytes = skippedBytes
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
	local initialVersion = readU8(bytecode, 0)
	if initialVersion == 0 then
		local errorLength, errorStart = readVarInt(bytecode, 1)
		local compilerMessage = errorLength and bytecode:sub(errorStart + 1, errorStart + errorLength)
			or "compiler returned an error chunk without a readable message"
		return nil, "compiler error chunk: " .. tostring(compilerMessage)
	end
	local encodingKey, keyErr, protoBoundaries = determineEncodingKey(bytecode, cfgParam)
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
	if stringCount == nil then
		addDebugComment("disassemble: Failed to read string count")
		return nil, "failed to read string count"
	end
	pos = newPos
	if stringCount > #bytecode - pos then
		return nil, "invalid string count exceeds remaining bytecode capacity"
	end
	addDebugCommentf("disassemble: String count = %d", stringCount)
	local strings = {}
	for i = 1, stringCount do
		if i % 256 == 0 then cooperativeCheckpoint() end
		local len, stringPos = readVarInt(bytecode, pos)
		if len == nil then
			return nil, "truncated string length at string index " .. tostring(i)
		end
		pos = stringPos
		if len > #bytecode - pos then
			return nil, "truncated string data at string index " .. tostring(i)
		end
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
			if strIdx == nil or strIdx < 1 or strIdx > #strings or newPos == nil or newPos <= pos then
				addDebugComment("disassemble: Invalid or truncated userdata type name string ref")
				return nil, "invalid or truncated userdata type name string ref"
			end
			pos = newPos
			userdataTypeNames[idx] = strings[strIdx]
			addDebugCommentf("disassemble: UserdataType[%d] = %s", idx, userdataTypeNames[idx])
			idx = readU8(bytecode, pos)
			if idx == nil then
				addDebugComment("disassemble: Truncated userdata type-name table terminator")
				return nil, "truncated userdata type-name table terminator"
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
		if i % 16 == 0 then cooperativeCheckpoint() end
		addDebugCommentf("disassemble: Parsing proto %d/%d", i, protoCount)
		local proto, newPos, parseError = parseProto(
            bytecode, pos, strings, i - 1, typesVersion, version, deserializer, encodingKey,
            protoBoundaries and protoBoundaries[i] or nil
        )
		if not proto then
			local failureOffset = tonumber(newPos) or pos
			local failureStage = tostring(parseError or "unknown parser stage")
			addDebugCommentf("disassemble: Failed to parse proto %d at byte offset %d (%s)", i - 1, failureOffset, failureStage)
			return nil, string.format("failed to parse proto %d at byte offset %d (%s)", i - 1, failureOffset, failureStage)
		end
		protos[i] = proto
		pos = newPos
	end
	local entryPoint, newPos = readVarInt(bytecode, pos)
	if entryPoint == nil then
		addDebugComment("disassemble: Failed to read entry proto")
		return nil, "failed to read entry proto"
	end
	if entryPoint < 0 or entryPoint >= protoCount then
		return nil, "invalid entry proto index: " .. tostring(entryPoint)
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
if type(OriginalExecutorDecompiler) == "function" then
    rawset(VeloxEnvironment, "__VELOX_NATIVE_DECOMPILER", OriginalExecutorDecompiler)
end
rawset(VeloxEnvironment, "__VELOX_HUB_DECOMPILER_ACTIVE", true)
VeloxEnvironment.decompile = decompiled
VeloxEnvironment.disassemble = disassemble

local DecompilerEnvironment = (type(getgenv) == "function" and getgenv()) or _G
local DecompilerPlayers = game:GetService("Players")
local DecompilerLocalPlayer = DecompilerPlayers.LocalPlayer
local DecompilerStarterPlayer = game:GetService("StarterPlayer")
local DecompilerStarterGui = game:GetService("StarterGui")
local DecompilerStarterPack = game:GetService("StarterPack")
local DecompilerPlayerSnapshot = {}

local DecompilerSettings = {
    outputFile = "Decompiled_GameScripts_V35.txt",
    sourceOutputFile = "Decompiled_GameScripts_V35_Source.txt",
    exportCombinedSource = true,
    includeSourceInReport = false,
    artifactFolder = "VeloxDecompiler_V35_Artifacts",
    backendMode = "fallback",
    performanceMode = "SAFE",
    enableAlternateRecovery = false,
    enablePostScanRecovery = true,
    postScanRecoveryMaxAttempts = 24,
    exportIndividualSources = false,
    exportRawBytecode = false,
    exportDisassembly = false,
    includePrototypeInspector = false,
    includeExcludedPaths = false,
    includeVerboseDiagnostics = false,

    frameBudgetSeconds = 0.004,
    inventoryYieldEvery = 64,
    progressUpdateEvery = 16,
    progressUpdateIntervalSeconds = 0.4,
    interScriptYieldSeconds = 0.012,
    inspectorRefreshIntervalSeconds = 0.75,
    maxExcludedDetails = 50,
    autoStart = true,
}

local PERFORMANCE_PROFILES = {
    SAFE = {
        frameBudgetSeconds = 0.004,
        inventoryYieldEvery = 64,
        progressUpdateEvery = 16,
        progressUpdateIntervalSeconds = 0.4,
        interScriptYieldSeconds = 0.012,
        inspectorRefreshIntervalSeconds = 0.75,
    },
    BALANCED = {
        frameBudgetSeconds = 0.009,
        inventoryYieldEvery = 128,
        progressUpdateEvery = 12,
        progressUpdateIntervalSeconds = 0.24,
        interScriptYieldSeconds = 0.006,
        inspectorRefreshIntervalSeconds = 0.45,
    },
    FAST = {
        frameBudgetSeconds = 0.014,
        inventoryYieldEvery = 192,
        progressUpdateEvery = 8,
        progressUpdateIntervalSeconds = 0.16,
        interScriptYieldSeconds = 0,
        inspectorRefreshIntervalSeconds = 0.3,
    },
}

local function applyPerformanceProfile(mode)
    local selected = PERFORMANCE_PROFILES[mode] and mode or "SAFE"
    local profile = PERFORMANCE_PROFILES[selected]
    DecompilerSettings.performanceMode = selected
    for key, value in pairs(profile) do
        DecompilerSettings[key] = value
    end
    return selected
end

applyPerformanceProfile(DecompilerSettings.performanceMode)

local DecompilerState = {
    running = false,
    stopRequested = false,
    phase = "Ready",
    current = 0,
    total = 0,
    instances = 0,
    localScripts = 0,
    moduleScripts = 0,
    filteredScripts = 0,
    systemExcluded = 0,
    nonGameExcluded = 0,
    uncertainSkipped = 0,
    exported = 0,
    partials = 0,
    duplicates = 0,
    failures = 0,
    activity = "Ready to scan game-specific scripts.",
    performanceSummary = "Performance telemetry: waiting for scan.",
    lastOutput = nil,
    records = {},
}

local DecompilerUI = {}

local function getExecutorLabel()
    local candidates = {}
    local function addCandidate(fn)
        if type(fn) == "function" then
            candidates[#candidates + 1] = fn
        end
    end

    addCandidate(DecompilerEnvironment.identifyexecutor)
    addCandidate(DecompilerEnvironment.getexecutorname)
    addCandidate(identifyexecutor)
    addCandidate(getexecutorname)

    for _, fn in ipairs(candidates) do
        local ok, name, version = pcall(fn)
        if ok then
            if type(name) == "table" then
                name = name.Name or name.name or name.ExecutorName or name.executorName
            end
            if type(name) == "string" and name:match("%S") then
                name = name:gsub("[%c]", " "):sub(1, 80)
                if type(version) == "string" and version:match("%S") then
                    version = version:gsub("[%c]", " "):sub(1, 40)
                    return name .. " " .. version
                end
                return name
            end
        end
    end

    return "Unknown / not exposed"
end

local function uiCreate(className, parent, properties)
    local object = Instance.new(className)
    for property, value in pairs(properties or {}) do
        pcall(function()
            object[property] = value
        end)
    end
    object.Parent = parent
    return object
end

local function uiCorner(parent, radius)
    uiCreate("UICorner", parent, {
        CornerRadius = UDim.new(0, radius),
    })
end

local UIColors = {
    black = Color3.fromRGB(0, 0, 0),
    nearBlack = Color3.fromRGB(10, 10, 10),
    charcoal = Color3.fromRGB(21, 21, 21),
    gray = Color3.fromRGB(128, 128, 128),
    lightGray = Color3.fromRGB(192, 192, 192),
    white = Color3.fromRGB(255, 255, 255),
}

local TweenService = game:GetService("TweenService")

local function uiTween(instance, duration, properties, reverses)
    local ok, tween = pcall(function()
        return TweenService:Create(
            instance,
            TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, reverses == true),
            properties
        )
    end)
    if ok and tween then
        tween:Play()
        return tween
    end
    return nil
end

local function uiLabel(parent, text, size, position, dimensions, color, font)
    return uiCreate("TextLabel", parent, {
        BackgroundTransparency = 1,
        Text = text,
        TextSize = size,
        TextColor3 = color or UIColors.lightGray,
        Font = font or Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center,
        Position = position,
        Size = dimensions,
        TextWrapped = true,
    })
end

local function uiButton(parent, text, position, dimensions)
    local button = uiCreate("TextButton", parent, {
        Text = text,
        TextSize = 11,
        TextColor3 = UIColors.white,
        Font = Enum.Font.GothamBold,
        BackgroundColor3 = UIColors.charcoal,
        BorderSizePixel = 0,
        Position = position,
        Size = dimensions,
        AutoButtonColor = false,
    })
    uiCorner(button, 7)
    uiCreate("UIStroke", button, {
        Color = UIColors.gray,
        Transparency = 0.35,
        Thickness = 1,
    })
    button.MouseEnter:Connect(function()
        uiTween(button, 0.10, {BackgroundColor3 = UIColors.gray})
    end)
    button.MouseLeave:Connect(function()
        uiTween(button, 0.12, {BackgroundColor3 = UIColors.charcoal})
    end)
    button.Activated:Connect(function()
        uiTween(button, 0.08, {BackgroundColor3 = UIColors.gray}, true)
    end)
    return button
end

local function getGuiParent()
    if type(gethui) == "function" then
        local ok, parent = pcall(gethui)
        if ok and parent then
            return parent
        end
    end

    if DecompilerLocalPlayer then
        return DecompilerLocalPlayer:WaitForChild("PlayerGui")
    end

    error("No GUI parent is available.")
end

local lastInspectorUiRefreshAt = 0
local function updateDecompilerGui(phase, current, total, message, state)
    DecompilerState.phase = phase or DecompilerState.phase
    DecompilerState.current = current or DecompilerState.current
    DecompilerState.total = total or DecompilerState.total
    local activityText = tostring(message or DecompilerState.activity)

    if #activityText > 1200 then
        activityText = string.sub(activityText, 1, 1197) .. "..."
    end
    DecompilerState.activity = activityText

    local ratio = 0
    if DecompilerState.total > 0 then
        ratio = math.clamp(DecompilerState.current / DecompilerState.total, 0, 1)
    elseif state == "COMPLETE" then
        ratio = 1
    end

    pcall(function()
        if not DecompilerUI.gui or not DecompilerUI.gui.Parent then
            return
        end

        local label = state or (DecompilerState.running and "SCANNING" or "READY")
        DecompilerUI.status.Text = "● " .. tostring(label)
        DecompilerUI.progressText.Text = string.format(
            "%s  %d / %d",
            tostring(phase or "Working"),
            DecompilerState.current,
            DecompilerState.total
        )
        if DecompilerUI.barTween then
            pcall(function() DecompilerUI.barTween:Cancel() end)
        end
        DecompilerUI.barTween = uiTween(DecompilerUI.barFill, 0.14, {
            Size = UDim2.new(ratio, 0, 1, 0),
        })
        DecompilerUI.phase.Text = "Phase: " .. tostring(phase or "Idle")
        DecompilerUI.scriptsValue.Text = string.format(
            "%d  (%d Local / %d Module)",
            DecompilerState.localScripts + DecompilerState.moduleScripts,
            DecompilerState.localScripts,
            DecompilerState.moduleScripts
        )
        DecompilerUI.exportedValue.Text = tostring(DecompilerState.exported)
        DecompilerUI.partialsValue.Text = tostring(DecompilerState.partials)
        DecompilerUI.failuresValue.Text = tostring(DecompilerState.failures)
        DecompilerUI.filterSummary.Text = string.format(
            "Duplicates: %d | Excluded: system %d | non-game %d | uncertain %d\n%s",
            DecompilerState.duplicates,
            DecompilerState.systemExcluded,
            DecompilerState.nonGameExcluded,
            DecompilerState.uncertainSkipped,
            tostring(DecompilerState.performanceSummary or "Performance telemetry unavailable.")
        )
        DecompilerUI.activity.Text = DecompilerState.activity
        DecompilerUI.status.TextColor3 = UIColors.white
        local now = os.clock()
        local inspectorRefreshDue = not DecompilerState.running
            or (now - lastInspectorUiRefreshAt) >= (DecompilerSettings.inspectorRefreshIntervalSeconds or 0.6)
        if inspectorRefreshDue and DecompilerUI.inspectorPanel and DecompilerUI.inspectorPanel.Visible
            and type(DecompilerUI.refreshInspector) == "function" then
            lastInspectorUiRefreshAt = now
            pcall(DecompilerUI.refreshInspector, false)
        end
    end)
end

local function buildDecompilerGui()
    if DecompilerUI.gui and DecompilerUI.gui.Parent then
        return true
    end

    for _, connection in ipairs(DecompilerUI.connections or {}) do
        pcall(function() connection:Disconnect() end)
    end
    DecompilerUI.connections = {}
    local function connect(signal, callback)
        local connection = signal:Connect(callback)
        DecompilerUI.connections[#DecompilerUI.connections + 1] = connection
        return connection
    end

    local parent = getGuiParent()
    local old = parent:FindFirstChild("VeloxAutoDecompilerUI")
    if old then
        old:Destroy()
    end

    local gui = uiCreate("ScreenGui", parent, {
        Name = "VeloxAutoDecompilerUI",
        ResetOnSpawn = false,
        IgnoreGuiInset = true,
        DisplayOrder = 9999,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    })

    local panel = uiCreate("Frame", gui, {
        Name = "Panel",
        AnchorPoint = Vector2.new(0.5, 0),
        Position = UDim2.new(0.5, 0, 0.03, 0),
        Size = UDim2.new(0.94, 0, 0.92, 0),
        BackgroundColor3 = UIColors.black,
        BorderSizePixel = 0,
        Active = true,
        ClipsDescendants = true,
    })
    uiCorner(panel, 12)
    uiCreate("UISizeConstraint", panel, {
        MinSize = Vector2.new(260, 0),
        MaxSize = Vector2.new(440, 420),
    })
    uiCreate("UIStroke", panel, {
        Color = UIColors.gray,
        Transparency = 0.25,
        Thickness = 1,
    })

    local header = uiCreate("Frame", panel, {
        Name = "Header",
        Size = UDim2.new(1, 0, 0, 42),
        BackgroundColor3 = UIColors.nearBlack,
        BorderSizePixel = 0,
        Active = true,
    })
    uiLabel(
        header,
        "VELOX HUB  /  DECOMPILER V35",
        13,
        UDim2.fromOffset(12, 0),
        UDim2.new(1, -64, 1, 0),
        UIColors.white,
        Enum.Font.GothamBold
    )

    local optionsButton = uiButton(
        header,
        "⚙",
        UDim2.new(1, -68, 0, 8),
        UDim2.fromOffset(26, 25)
    )
    local minimize = uiButton(
        header,
        "—",
        UDim2.new(1, -36, 0, 8),
        UDim2.fromOffset(26, 25)
    )

    local content = uiCreate("Frame", panel, {
        Name = "Content",
        Position = UDim2.fromOffset(0, 44),
        Size = UDim2.new(1, 0, 1, -44),
        BackgroundTransparency = 1,
    })

    local dashboard = uiCreate("Frame", content, {
        Name = "Dashboard",
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
    })
    local status = uiLabel(
        dashboard, "● READY", 11,
        UDim2.fromOffset(12, 0), UDim2.new(1, -24, 0, 18),
        UIColors.white, Enum.Font.GothamBold
    )
    local progressText = uiLabel(
        dashboard, "Waiting to scan", 11,
        UDim2.fromOffset(12, 20), UDim2.new(1, -24, 0, 18),
        UIColors.lightGray
    )

    local barBack = uiCreate("Frame", dashboard, {
        Position = UDim2.fromOffset(12, 42),
        Size = UDim2.new(1, -24, 0, 8),
        BackgroundColor3 = UIColors.charcoal,
        BorderSizePixel = 0,
    })
    uiCorner(barBack, 5)
    local barFill = uiCreate("Frame", barBack, {
        Size = UDim2.new(0, 0, 1, 0),
        BackgroundColor3 = UIColors.white,
        BorderSizePixel = 0,
    })
    uiCorner(barFill, 5)

    local phase = uiLabel(
        dashboard, "Phase: Idle", 10,
        UDim2.fromOffset(12, 54), UDim2.new(1, -24, 0, 18),
        UIColors.gray
    )

    local function statCard(name, xPosition, yPosition, initial)
        local card = uiCreate("Frame", dashboard, {
            Position = UDim2.new(xPosition, xPosition == 0 and 12 or 6, 0, yPosition),
            Size = UDim2.new(0.5, -18, 0, 46),
            BackgroundColor3 = UIColors.nearBlack,
            BorderSizePixel = 0,
        })
        uiCorner(card, 8)
        uiCreate("UIStroke", card, {
            Color = UIColors.gray,
            Transparency = 0.65,
            Thickness = 1,
        })
        uiLabel(
            card, name, 9,
            UDim2.fromOffset(9, 3), UDim2.new(1, -18, 0, 15),
            UIColors.gray, Enum.Font.Gotham
        )
        return uiLabel(
            card, initial or "0", 15,
            UDim2.fromOffset(9, 18), UDim2.new(1, -18, 0, 23),
            UIColors.white, Enum.Font.GothamBold
        )
    end

    local scriptsValue = statCard("GAME SCRIPTS FOUND", 0, 68, "0")
    local exportedValue = statCard("VALIDATED (SYNTAX)", 0.5, 68, "0")
    local partialsValue = statCard("PARTIAL / UNVERIFIED", 0, 116, "0")
    local failuresValue = statCard("FAILED", 0.5, 116, "0")

    local filterSummary = uiLabel(
        dashboard, "Excluded: system 0  |  non-game 0  |  uncertain 0", 9,
        UDim2.fromOffset(12, 168), UDim2.new(1, -24, 0, 31),
        UIColors.gray, Enum.Font.Code
    )
    uiLabel(
        dashboard, "LIVE ACTIVITY", 9,
        UDim2.fromOffset(12, 204), UDim2.new(1, -24, 0, 14),
        UIColors.gray, Enum.Font.GothamBold
    )
    local activity = uiLabel(
        dashboard, "Ready to scan game-specific LocalScripts and ModuleScripts.",
        10, UDim2.fromOffset(12, 220), UDim2.new(1, -24, 0, 36),
        UIColors.lightGray, Enum.Font.Code
    )
    activity.TextYAlignment = Enum.TextYAlignment.Top

    local startButton = uiButton(
        dashboard, "START / RESCAN",
        UDim2.new(0, 12, 0, 260), UDim2.new(0.5, -18, 0, 30)
    )
    local stopButton = uiButton(
        dashboard, "STOP SCAN",
        UDim2.new(0.5, 6, 0, 260), UDim2.new(0.5, -18, 0, 30)
    )
    local viewButton = uiButton(
        dashboard, "VIEW DECOMPILED REPORT",
        UDim2.new(0, 12, 0, 295), UDim2.new(1, -24, 0, 30)
    )
    local scriptInspectorButton = uiButton(
        dashboard, "LIVE SCRIPT INSPECTOR",
        UDim2.new(0, 12, 0, 330), UDim2.new(1, -24, 0, 30)
    )

    local settingsPanel = uiCreate("Frame", content, {
        Name = "AdvancedOptions",
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Visible = false,
    })
    local settingsBackButton = uiButton(
        settingsPanel, "← BACK TO DASHBOARD",
        UDim2.fromOffset(12, 0), UDim2.new(1, -24, 0, 30)
    )
    uiLabel(
        settingsPanel, "ADVANCED DECOMPILER OPTIONS", 10,
        UDim2.fromOffset(12, 36), UDim2.new(1, -24, 0, 18),
        UIColors.gray, Enum.Font.GothamBold
    )
    local backendModeButton = uiButton(
        settingsPanel, "BACKEND: AUTO FALLBACK",
        UDim2.fromOffset(12, 60), UDim2.new(1, -24, 0, 30)
    )
    local sourceExportButton = uiButton(
        settingsPanel, "INDIVIDUAL SOURCE EXPORT: OFF",
        UDim2.fromOffset(12, 96), UDim2.new(1, -24, 0, 30)
    )
    local combinedSourceExportButton = uiButton(
        settingsPanel, "COMBINED SOURCE EXPORT: ON",
        UDim2.fromOffset(12, 132), UDim2.new(1, -24, 0, 30)
    )
    local bytecodeExportButton = uiButton(
        settingsPanel, "RAW BYTECODE EXPORT: OFF",
        UDim2.fromOffset(12, 168), UDim2.new(1, -24, 0, 30)
    )
    local disassemblyExportButton = uiButton(
        settingsPanel, "DISASSEMBLY EXPORT: OFF",
        UDim2.fromOffset(12, 204), UDim2.new(1, -24, 0, 30)
    )
    local embedSourceButton = uiButton(
        settingsPanel, "EMBED SOURCE IN REPORT: OFF",
        UDim2.fromOffset(12, 240), UDim2.new(1, -24, 0, 30)
    )
    local performanceModeButton = uiButton(
        settingsPanel, "PERFORMANCE MODE: SAFE",
        UDim2.fromOffset(12, 276), UDim2.new(1, -24, 0, 30)
    )
    local postScanRecoveryButton = uiButton(
        settingsPanel, "POST-SCAN PARTIAL RECOVERY: ON",
        UDim2.fromOffset(12, 312), UDim2.new(1, -24, 0, 30)
    )
    local inspectorInfo = uiLabel(
        settingsPanel, "SAFE yields more often. Post-scan recovery retries only partial Velox results after the main scan, using cooperative yields. A single native executor call cannot be preempted.",
        9, UDim2.fromOffset(12, 348), UDim2.new(1, -24, 0, 28),
        UIColors.lightGray, Enum.Font.Code
    )
    inspectorInfo.TextWrapped = true
    inspectorInfo.TextYAlignment = Enum.TextYAlignment.Top

    local viewer = uiCreate("Frame", content, {
        Name = "ReportViewer",
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Visible = false,
    })
    local backButton = uiButton(
        viewer, "← BACK TO DASHBOARD",
        UDim2.fromOffset(12, 0), UDim2.new(1, -24, 0, 30)
    )
    local previousPageButton = uiButton(
        viewer, "PREVIOUS PAGE",
        UDim2.fromOffset(12, 38), UDim2.new(0.5, -18, 0, 28)
    )
    local nextPageButton = uiButton(
        viewer, "NEXT PAGE",
        UDim2.new(0.5, 6, 0, 38), UDim2.new(0.5, -18, 0, 28)
    )
    local reportPageLabel = uiLabel(
        viewer, "Page 1 / 1", 9,
        UDim2.fromOffset(12, 68), UDim2.new(1, -24, 0, 16),
        UIColors.gray, Enum.Font.Code
    )

    local reportScroll = uiCreate("ScrollingFrame", viewer, {
        Name = "ReportScroll",
        Position = UDim2.fromOffset(12, 88),
        Size = UDim2.new(1, -24, 1, -98),
        BackgroundColor3 = UIColors.nearBlack,
        BorderSizePixel = 0,
        ScrollBarThickness = 5,
        ScrollBarImageColor3 = UIColors.gray,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
    })
    uiCorner(reportScroll, 7)
    local reportText = uiLabel(
        reportScroll,
        "No report is available yet. Start a scan to generate the output.",
        10,
        UDim2.fromOffset(8, 8),
        UDim2.new(1, -16, 0, 0),
        UIColors.lightGray,
        Enum.Font.Code
    )
    reportText.TextYAlignment = Enum.TextYAlignment.Top
    reportText.TextWrapped = true
    reportText.AutomaticSize = Enum.AutomaticSize.Y

    local inspectorPanel = uiCreate("Frame", content, {
        Name = "ScriptInspector",
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Visible = false,
    })
    local inspectorListPanel = uiCreate("Frame", inspectorPanel, {
        Name = "ScriptListPanel",
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
    })
    local inspectorBackButton = uiButton(
        inspectorListPanel, "← BACK TO DASHBOARD",
        UDim2.fromOffset(12, 0), UDim2.new(1, -24, 0, 28)
    )
    local inspectorFilterButton = uiButton(
        inspectorListPanel, "FILTER: ALL",
        UDim2.fromOffset(12, 34), UDim2.new(0.5, -18, 0, 27)
    )
    local inspectorRefreshButton = uiButton(
        inspectorListPanel, "REFRESH LIST",
        UDim2.new(0.5, 6, 0, 34), UDim2.new(0.5, -18, 0, 27)
    )
    local inspectorSummary = uiLabel(
        inspectorListPanel, "No script results yet. Start a scan.", 9,
        UDim2.fromOffset(12, 65), UDim2.new(1, -24, 0, 16),
        UIColors.gray, Enum.Font.Code
    )
    local inspectorList = uiCreate("ScrollingFrame", inspectorListPanel, {
        Name = "ScriptList",
        Position = UDim2.fromOffset(12, 86),
        Size = UDim2.new(1, -24, 1, -96),
        BackgroundColor3 = UIColors.nearBlack,
        BorderSizePixel = 0,
        ScrollBarThickness = 5,
        ScrollBarImageColor3 = UIColors.gray,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
    })
    uiCorner(inspectorList, 7)

    local inspectorDetailPanel = uiCreate("Frame", inspectorPanel, {
        Name = "ScriptDetailPanel",
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Visible = false,
    })
    local inspectorDetailBackButton = uiButton(
        inspectorDetailPanel, "← BACK TO SCRIPT LIST",
        UDim2.fromOffset(12, 0), UDim2.new(1, -24, 0, 28)
    )
    local inspectorCopyButton = uiButton(
        inspectorDetailPanel, "COPY SOURCE",
        UDim2.fromOffset(12, 34), UDim2.new(1, -24, 0, 27)
    )
    local inspectorDetailInfo = uiLabel(
        inspectorDetailPanel, "Select a script to inspect its reconstructed source.", 9,
        UDim2.fromOffset(12, 65), UDim2.new(1, -24, 0, 34),
        UIColors.white, Enum.Font.Code
    )
    inspectorDetailInfo.TextYAlignment = Enum.TextYAlignment.Top
    local inspectorDiagnostics = uiLabel(
        inspectorDetailPanel, "Diagnostics will appear here.", 9,
        UDim2.fromOffset(12, 102), UDim2.new(1, -24, 0, 54),
        UIColors.lightGray, Enum.Font.Code
    )
    inspectorDiagnostics.TextYAlignment = Enum.TextYAlignment.Top
    inspectorDiagnostics.TextWrapped = true
    local inspectorSource = uiCreate("TextBox", inspectorDetailPanel, {
        Name = "SourceText",
        Position = UDim2.fromOffset(12, 160),
        Size = UDim2.new(1, -24, 1, -170),
        BackgroundColor3 = UIColors.nearBlack,
        BorderSizePixel = 0,
        Text = "No reconstructed source is available for this script.",
        TextColor3 = UIColors.white,
        TextSize = 10,
        Font = Enum.Font.Code,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top,
        TextWrapped = false,
        TextEditable = false,
        ClearTextOnFocus = false,
        MultiLine = true,
    })
    uiCorner(inspectorSource, 7)

    local inspectorFilterModes = {"ALL", "VALIDATED", "PARTIAL", "FAILED"}
    local inspectorFilterIndex = 1
    local inspectorRenderedCount = 0
    local inspectorVisibleCount = 0
    local inspectorRows = {}
    local selectedInspectorRecord = nil

    local function copyInspectorSource()
        local selectedSource = selectedInspectorRecord and selectedInspectorRecord.sourceText
        if not selectedInspectorRecord or selectedInspectorRecord.sourceGenerated ~= true
            or type(selectedSource) ~= "string" or selectedSource == "" then
            inspectorCopyButton.Text = "NO SOURCE AVAILABLE"
            return false
        end
        local providers = {}
        if type(DecompilerEnvironment.setclipboard) == "function" then
            providers[#providers + 1] = DecompilerEnvironment.setclipboard
        end
        if type(DecompilerEnvironment.toclipboard) == "function" then
            providers[#providers + 1] = DecompilerEnvironment.toclipboard
        end
        if type(setclipboard) == "function" then
            providers[#providers + 1] = setclipboard
        end
        if type(toclipboard) == "function" then
            providers[#providers + 1] = toclipboard
        end
        local synLibrary = DecompilerEnvironment.syn or (type(syn) == "table" and syn or nil)
        if type(synLibrary) == "table" and type(synLibrary.write_clipboard) == "function" then
            providers[#providers + 1] = synLibrary.write_clipboard
        end
        for _, provider in ipairs(providers) do
            local copied = pcall(provider, selectedSource)
            if copied then
                inspectorCopyButton.Text = "SOURCE COPIED"
                task.delay(1.2, function()
                    if inspectorCopyButton and inspectorCopyButton.Parent then
                        inspectorCopyButton.Text = "COPY SOURCE"
                    end
                end)
                return true
            end
        end
        inspectorCopyButton.Text = "CLIPBOARD API UNAVAILABLE"
        return false
    end

    local function showInspectorRecord(record)
        selectedInspectorRecord = record
        inspectorListPanel.Visible = false
        inspectorDetailPanel.Visible = true
        inspectorCopyButton.Text = "COPY SOURCE"
        inspectorDetailInfo.Text = string.format(
            "[%s] %s\n%s | %s | %s | %d byte(s) | %s proto(s)",
            tostring(record.status or "UNKNOWN"),
            tostring(record.path or "<unknown>"),
            tostring(record.kind or "Script"),
            tostring(record.syntaxStatus or "syntax unknown"),
            tostring(record.backend or "backend unknown"),
            tonumber(record.bytecodeBytes) or 0,
            tostring(record.prototypeCount or record.protoCount or "?")
        )
        local diagnosticLines = {}
        if record.reason and record.reason ~= "" then
            diagnosticLines[#diagnosticLines + 1] = "Reason: " .. tostring(record.reason)
        end
        if record.failureStage then
            diagnosticLines[#diagnosticLines + 1] = "Failure stage: " .. tostring(record.failureStage)
        end
        for _, warning in ipairs(record.parserWarnings or {}) do
            if #diagnosticLines >= 5 then break end
            diagnosticLines[#diagnosticLines + 1] = "Parser: " .. tostring(warning)
        end
        for _, warning in ipairs(record.cfgWarnings or {}) do
            if #diagnosticLines >= 7 then break end
            diagnosticLines[#diagnosticLines + 1] = "CFG: " .. tostring(warning)
        end
        if record.nativeBackendError then
            diagnosticLines[#diagnosticLines + 1] = "Native fallback: " .. tostring(record.nativeBackendError)
        end
        if record.recoveryAttempted then
            diagnosticLines[#diagnosticLines + 1] = "Recovery: " .. tostring(record.recoverySelected or "attempted")
        end
        if record.postScanRecoveryAttempted then
            diagnosticLines[#diagnosticLines + 1] = "Post-scan recovery: " .. tostring(record.postScanRecoverySelected or "attempted")
            if record.postScanRecoveryReason then
                diagnosticLines[#diagnosticLines + 1] = "Recovery detail: " .. tostring(record.postScanRecoveryReason)
            end
        end
        if #diagnosticLines == 0 then
            diagnosticLines[1] = "No reconstruction warnings were recorded. Syntax validation does not prove runtime equivalence."
        end
        local diagnosticText = table.concat(diagnosticLines, "\n")
        if #diagnosticText > 1800 then
            diagnosticText = diagnosticText:sub(1, 1797) .. "..."
        end
        inspectorDiagnostics.Text = diagnosticText
        if record.sourceGenerated == true and type(record.sourceText) == "string" and record.sourceText ~= "" then
            local sourcePreviewLimit = 60000
            if #record.sourceText > sourcePreviewLimit then
                inspectorSource.Text = record.sourceText:sub(1, sourcePreviewLimit)
                    .. "\n\n-- [DISPLAY TRUNCATED: use COPY SOURCE for the complete reconstructed script]"
                inspectorDiagnostics.Text = inspectorDiagnostics.Text
                    .. "\nSource preview limited to 60,000 characters; Copy Source copies the complete result."
            else
                inspectorSource.Text = record.sourceText
            end
        else
            inspectorSource.Text = "No reconstructed source is available for this script.\n\nThe parser or bytecode capture failed before source generation."
        end
    end

    local function refreshInspectorList(forceRebuild)
        local records = DecompilerState.records or {}
        if forceRebuild or #records < inspectorRenderedCount then
            for _, row in ipairs(inspectorRows) do
                pcall(function() row:Destroy() end)
            end
            inspectorRows = {}
            inspectorRenderedCount = 0
            inspectorVisibleCount = 0
        end
        local selectedFilter = inspectorFilterModes[inspectorFilterIndex] or "ALL"
        inspectorFilterButton.Text = "FILTER: " .. selectedFilter
        for recordIndex = inspectorRenderedCount + 1, #records do
            local record = records[recordIndex]
            inspectorRenderedCount = recordIndex
            local recordStatus = tostring(record.status or "UNKNOWN")
            if selectedFilter == "ALL" or selectedFilter == recordStatus then
                inspectorVisibleCount += 1
                local title = string.format("[%s] %s", recordStatus, tostring(record.path or record.name or "<unknown>"))
                if #title > 76 then title = title:sub(1, 73) .. "..." end
                local row = uiButton(
                    inspectorList, title,
                    UDim2.fromOffset(6, (inspectorVisibleCount - 1) * 29 + 4),
                    UDim2.new(1, -16, 0, 25)
                )
                row.Name = "ScriptResult_" .. tostring(recordIndex)
                row.TextSize = 9
                row.TextWrapped = false
                row.TextTruncate = Enum.TextTruncate.AtEnd
                inspectorRows[#inspectorRows + 1] = row
                row.Activated:Connect(function()
                    showInspectorRecord(record)
                end)
            end
        end
        inspectorSummary.Text = string.format(
            "Showing %d / %d script result(s) | scan: %s",
            inspectorVisibleCount, #records, DecompilerState.running and "running" or "stopped"
        )
        if inspectorVisibleCount == 0 then
            inspectorSummary.Text = #records == 0
                and "No results yet. The list updates as scripts finish."
                or "No scripts match this filter."
        end
    end

    local function openInspector()
        refreshInspectorList(true)
        inspectorDetailPanel.Visible = false
        inspectorListPanel.Visible = true
        dashboard.Visible = false
        viewer.Visible = false
        settingsPanel.Visible = false
        inspectorPanel.Visible = true
    end

    local REPORT_PAGE_CHARS = 40000
    local currentReportPage = 1
    local cachedReport = nil
    local cachedPageRanges = {}
    local function renderReportPage(requestedPage)
        local report = DecompilerState.lastOutput
        if type(report) ~= "string" or report == "" then
            report = "No report is available yet. Start a scan to generate the output."
        end

        if cachedReport ~= report then
            local pageRanges = {}
            local firstByte = 1
            while firstByte <= #report do
                local lastByte = math.min(#report, firstByte + REPORT_PAGE_CHARS - 1)
                while lastByte < #report do
                    local nextByte = string.byte(report, lastByte + 1)
                    if nextByte and nextByte >= 128 and nextByte <= 191 then
                        lastByte -= 1
                    else
                        break
                    end
                end
                if lastByte < firstByte then
                    lastByte = math.min(#report, firstByte + REPORT_PAGE_CHARS - 1)
                end
                pageRanges[#pageRanges + 1] = {firstByte, lastByte}
                firstByte = lastByte + 1
            end
            cachedReport = report
            cachedPageRanges = pageRanges
        end
        local pageRanges = cachedPageRanges
        local pageCount = math.max(1, #pageRanges)
        currentReportPage = math.clamp(math.floor(tonumber(requestedPage) or 1), 1, pageCount)
        local pageRange = pageRanges[currentReportPage]
        local pageText = string.sub(report, pageRange[1], pageRange[2])
        local displayOk, displayError = pcall(function()
            reportText.Text = pageText
        end)
        if not displayOk then

            pcall(function()
                reportText.Text = "This report page could not be displayed. The complete report remains available in the exported text file."
            end)
            warn("[Velox Decompiler] Report page display failed: " .. tostring(displayError))
        end

        reportPageLabel.Text = string.format("Page %d / %d  |  %d total characters", currentReportPage, pageCount, #report)
        previousPageButton.Active = currentReportPage > 1
        nextPageButton.Active = currentReportPage < pageCount
        reportScroll.CanvasPosition = Vector2.new(0, 0)
    end

    local function refreshAdvancedOptions()
        local backendLabels = {
            velox = "BACKEND: VELOX ONLY",
            fallback = "BACKEND: AUTO FALLBACK",
            native_first = "BACKEND: NATIVE FIRST",
        }
        backendModeButton.Text = backendLabels[DecompilerSettings.backendMode] or backendLabels.fallback
        sourceExportButton.Text = "INDIVIDUAL SOURCE EXPORT: " .. (DecompilerSettings.exportIndividualSources and "ON" or "OFF")
        combinedSourceExportButton.Text = "COMBINED SOURCE EXPORT: " .. (DecompilerSettings.exportCombinedSource and "ON" or "OFF")
        bytecodeExportButton.Text = "RAW BYTECODE EXPORT: " .. (DecompilerSettings.exportRawBytecode and "ON" or "OFF")
        disassemblyExportButton.Text = "DISASSEMBLY EXPORT: " .. (DecompilerSettings.exportDisassembly and "ON" or "OFF")
        embedSourceButton.Text = "EMBED SOURCE IN REPORT: " .. (DecompilerSettings.includeSourceInReport and "ON" or "OFF")
        performanceModeButton.Text = "PERFORMANCE MODE: " .. tostring(DecompilerSettings.performanceMode or "SAFE")
        postScanRecoveryButton.Text = "POST-SCAN PARTIAL RECOVERY: " .. (DecompilerSettings.enablePostScanRecovery and "ON" or "OFF")
    end
    refreshAdvancedOptions()

    connect(optionsButton.Activated, function()
        dashboard.Visible = false
        viewer.Visible = false
        inspectorPanel.Visible = false
        settingsPanel.Visible = true
    end)
    connect(settingsBackButton.Activated, function()
        settingsPanel.Visible = false
        dashboard.Visible = true
    end)
    connect(backendModeButton.Activated, function()
        local modes = {"velox", "fallback", "native_first"}
        local current = table.find(modes, DecompilerSettings.backendMode) or 1
        DecompilerSettings.backendMode = modes[(current % #modes) + 1]
        Config.nativeBackendMode = DecompilerSettings.backendMode
        refreshAdvancedOptions()
    end)
    connect(sourceExportButton.Activated, function()
        DecompilerSettings.exportIndividualSources = not DecompilerSettings.exportIndividualSources
        refreshAdvancedOptions()
    end)
    connect(combinedSourceExportButton.Activated, function()
        DecompilerSettings.exportCombinedSource = not DecompilerSettings.exportCombinedSource
        refreshAdvancedOptions()
    end)
    connect(bytecodeExportButton.Activated, function()
        DecompilerSettings.exportRawBytecode = not DecompilerSettings.exportRawBytecode
        refreshAdvancedOptions()
    end)
    connect(disassemblyExportButton.Activated, function()
        DecompilerSettings.exportDisassembly = not DecompilerSettings.exportDisassembly
        refreshAdvancedOptions()
    end)
    connect(embedSourceButton.Activated, function()
        DecompilerSettings.includeSourceInReport = not DecompilerSettings.includeSourceInReport
        refreshAdvancedOptions()
    end)
    connect(performanceModeButton.Activated, function()
        local modes = {"SAFE", "BALANCED", "FAST"}
        local current = table.find(modes, DecompilerSettings.performanceMode) or 1
        applyPerformanceProfile(modes[(current % #modes) + 1])
        refreshAdvancedOptions()
    end)
    connect(postScanRecoveryButton.Activated, function()
        DecompilerSettings.enablePostScanRecovery = not DecompilerSettings.enablePostScanRecovery
        refreshAdvancedOptions()
    end)

    connect(minimize.Activated, function()
        local expanded = content.Visible
        content.Visible = not expanded
        minimize.Text = expanded and "+" or "—"
        uiTween(panel, 0.16, {
            Size = expanded and UDim2.new(0.94, 0, 0, 44) or UDim2.new(0.94, 0, 0.92, 0),
        })
    end)

    connect(startButton.Activated, function()
        if type(DecompilerEnvironment.startAutoDecompile) == "function" then
            task.spawn(DecompilerEnvironment.startAutoDecompile)
        end
    end)

    connect(stopButton.Activated, function()
        if DecompilerState.running then
            DecompilerState.stopRequested = true
            updateDecompilerGui(
                DecompilerState.phase,
                DecompilerState.current,
                DecompilerState.total,
                "Stop requested. Finishing the current script and saving partial results.",
                "STOPPING"
            )
        end
    end)

    connect(viewButton.Activated, function()
        renderReportPage(1)
        dashboard.Visible = false
        inspectorPanel.Visible = false
        viewer.Visible = true
    end)
    connect(scriptInspectorButton.Activated, openInspector)
    connect(inspectorBackButton.Activated, function()
        inspectorPanel.Visible = false
        dashboard.Visible = true
    end)
    connect(inspectorFilterButton.Activated, function()
        inspectorFilterIndex = (inspectorFilterIndex % #inspectorFilterModes) + 1
        refreshInspectorList(true)
    end)
    connect(inspectorRefreshButton.Activated, function()
        refreshInspectorList(true)
    end)
    connect(inspectorDetailBackButton.Activated, function()
        inspectorDetailPanel.Visible = false
        inspectorListPanel.Visible = true
        refreshInspectorList(false)
    end)
    connect(inspectorCopyButton.Activated, copyInspectorSource)
    connect(previousPageButton.Activated, function()
        renderReportPage(currentReportPage - 1)
    end)
    connect(nextPageButton.Activated, function()
        renderReportPage(currentReportPage + 1)
    end)
    connect(backButton.Activated, function()
        viewer.Visible = false
        dashboard.Visible = true
    end)

    local userInputService = game:GetService("UserInputService")
    local dragging = false
    local dragStart
    local startPosition

    connect(header.InputBegan, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPosition = panel.Position
            connect(input.Changed, function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                end
            end)
        end
    end)

    connect(userInputService.InputChanged, function(input)
        if dragging and (
            input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch
        ) then
            local delta = input.Position - dragStart
            panel.Position = UDim2.new(
                startPosition.X.Scale, startPosition.X.Offset + delta.X,
                startPosition.Y.Scale, startPosition.Y.Offset + delta.Y
            )
        end
    end)

    DecompilerUI.gui = gui
    DecompilerUI.panel = panel
    DecompilerUI.content = content
    DecompilerUI.dashboard = dashboard
    DecompilerUI.settingsPanel = settingsPanel
    DecompilerUI.viewer = viewer
    DecompilerUI.reportText = reportText
    DecompilerUI.inspectorPanel = inspectorPanel
    DecompilerUI.refreshInspector = refreshInspectorList
    DecompilerUI.renderReportPage = renderReportPage
    DecompilerUI.status = status
    DecompilerUI.progressText = progressText
    DecompilerUI.barFill = barFill
    DecompilerUI.phase = phase
    DecompilerUI.scriptsValue = scriptsValue
    DecompilerUI.exportedValue = exportedValue
    DecompilerUI.partialsValue = partialsValue
    DecompilerUI.failuresValue = failuresValue
    DecompilerUI.filterSummary = filterSummary
    DecompilerUI.activity = activity

    return true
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

local REMOTE_CLASS_NAMES = {
    RemoteEvent = true,
    RemoteFunction = true,
    UnreliableRemoteEvent = true,
}

local REMOTE_PATH_RESERVED_WORDS = {
    ["and"] = true, ["break"] = true, ["do"] = true, ["else"] = true,
    ["elseif"] = true, ["end"] = true, ["false"] = true, ["for"] = true,
    ["function"] = true, ["if"] = true, ["in"] = true, ["local"] = true,
    ["nil"] = true, ["not"] = true, ["or"] = true, ["repeat"] = true,
    ["return"] = true, ["then"] = true, ["true"] = true, ["until"] = true,
    ["while"] = true, ["continue"] = true, ["type"] = true, ["export"] = true,
    ["goto"] = true,
}

local function getRemoteClassName(instance)
    local className = instance.ClassName
    if REMOTE_CLASS_NAMES[className] then
        return className
    end
    return nil
end

local function buildRemoteSourcePath(instance)
    local segments = {}
    local current = instance
    while current and current ~= game do
        local nameOk, name = pcall(function()
            return current.Name
        end)
        if not nameOk or type(name) ~= "string" or name == "" then
            return nil
        end
        table.insert(segments, 1, name)
        local parentOk, parent = pcall(function()
            return current.Parent
        end)
        if not parentOk then
            return nil
        end
        current = parent
    end

    if current ~= game or #segments == 0 then
        return nil
    end

    local rootName = table.remove(segments, 1)
    local serviceOk, service = pcall(function()
        return game:GetService(rootName)
    end)
    local rootMatches = false
    if serviceOk and service then
        local matchOk, matches = pcall(function()
            return service == game:FindFirstChild(rootName)
        end)
        rootMatches = matchOk and matches == true
    end

    local expression
    if rootMatches then
        expression = "game:GetService(" .. string.format("%q", rootName) .. ")"
    else
        expression = "game:FindFirstChild(" .. string.format("%q", rootName) .. ")"
    end

    for _, name in ipairs(segments) do
        if name:match("^[%a_][%w_]*$") and not REMOTE_PATH_RESERVED_WORDS[name] then
            expression = expression .. "." .. name
        else
            expression = expression .. "[" .. string.format("%q", name) .. "]"
        end
    end
    return expression
end

local GAME_SCRIPT_ROOT_SERVICES = {
    ReplicatedStorage = true,
    StarterPlayer = true,
    StarterGui = true,
    StarterPack = true,
    Workspace = true,
}

local EXCLUDED_ROBLOX_ROOTS = {
    CoreGui = true,
    CorePackages = true,
    RobloxReplicatedStorage = true,
    PluginGuiService = true,
    RobloxGui = true,
}

local EXCLUDED_PLAYER_SYSTEM_ROOTS = {
    PlayerModule = true,
    CameraModule = true,
    ControlModule = true,
    RbxCharacterSounds = true,
    Chat = true,
    BubbleChat = true,
}

local EXCLUDED_PACKAGE_ROOTS = {
    Packages = true,
    _Index = true,
    Vendor = true,
    Vendors = true,
    ThirdParty = true,
    ThirdPartyModules = true,
    ThirdPartyLibraries = true,
    ExternalPackages = true,
}

local function isDescendantOf(instance, ancestor)
    local current = instance
    while current do
        if current == ancestor then
            return true
        end
        current = current.Parent
    end
    return false
end

local function getServiceRoot(instance)
    local root = instance
    while root and root.Parent and root.Parent ~= game do
        root = root.Parent
    end
    return root
end

local function getRelativeSegments(instance, ancestor)
    local segments = {}
    local current = instance
    while current and current ~= ancestor do
        table.insert(segments, 1, current.Name)
        current = current.Parent
    end
    if current ~= ancestor then
        return nil
    end
    return segments
end

local function findBySegments(root, segments)
    local current = root
    for _, name in ipairs(segments or {}) do
        if not current then
            return nil
        end
        current = current:FindFirstChild(name)
    end
    return current
end

local function hasExcludedPackageAncestor(instance, root)
    if not root or not isDescendantOf(instance, root) then
        return false
    end
    local current = instance.Parent
    while current and current ~= root do
        if EXCLUDED_PACKAGE_ROOTS[current.Name] then
            return true
        end
        current = current.Parent
    end
    return false
end

local function hasExcludedPlayerSystemAncestor(instance, root)
    local top = instance
    while top and top.Parent and top.Parent ~= root do
        top = top.Parent
    end
    return top ~= nil and top.Parent == root
        and EXCLUDED_PLAYER_SYSTEM_ROOTS[top.Name] == true
end

local HARD_EXCLUDED_ANCESTOR_NAMES = {
    CorePackage = true,
    CorePackages = true,
    PlayerModule = true,
}

local function hasHardExcludedAncestor(instance)
    local current = instance
    while current and current ~= game do
        if HARD_EXCLUDED_ANCESTOR_NAMES[current.Name] == true then
            return true, current.Name
        end
        current = current.Parent
    end
    return false, nil
end

local function matchesStarterTemplate(instance, runtimeRoot, templateRoot)
    if not runtimeRoot or not templateRoot or not isDescendantOf(instance, runtimeRoot) then
        return false
    end

    local segments = getRelativeSegments(instance, runtimeRoot)
    if not segments or #segments == 0 then
        return false
    end

    local template = findBySegments(templateRoot, segments)
    if not template then
        return false
    end

    local ok, sameClass = pcall(function()
        return template.ClassName == instance.ClassName
            and (template:IsA("LocalScript") or template:IsA("ModuleScript"))
    end)
    return ok and sameClass
end

local function isSystemPlayerClone(instance, runtimeRoot)
    return runtimeRoot ~= nil and isDescendantOf(instance, runtimeRoot)
        and hasExcludedPlayerSystemAncestor(instance, runtimeRoot)
end

local function classifyGameSpecificInstance(instance)
    local className = instance.ClassName
    local kind
    if className == "LocalScript" then
        kind = "LocalScript"
    elseif className == "ModuleScript" then
        kind = "ModuleScript"
    else
        return false, nil
    end

    local hardExcluded = hasHardExcludedAncestor(instance)
    if hardExcluded then
        return false, "system", kind
    end

    local serviceRoot = getServiceRoot(instance)
    if not serviceRoot or EXCLUDED_ROBLOX_ROOTS[serviceRoot.Name] then
        return false, "system", kind
    end

    if serviceRoot == DecompilerPlayers then
        local playerRoot = instance
        while playerRoot and playerRoot.Parent and playerRoot.Parent ~= DecompilerPlayers do
            playerRoot = playerRoot.Parent
        end
        if playerRoot ~= DecompilerLocalPlayer then
            return false, "system", kind
        end

        local starterPlayerScripts = DecompilerStarterPlayer:FindFirstChild("StarterPlayerScripts")
        local starterCharacterScripts = DecompilerStarterPlayer:FindFirstChild("StarterCharacterScripts")
        local starterGui = DecompilerStarterGui
        local starterPack = DecompilerStarterPack
        local playerScripts = DecompilerLocalPlayer:FindFirstChild("PlayerScripts")
        local playerGui = DecompilerLocalPlayer:FindFirstChild("PlayerGui")
        local backpack = DecompilerLocalPlayer:FindFirstChildOfClass("Backpack")

        if isSystemPlayerClone(instance, playerScripts)
            or isSystemPlayerClone(instance, starterPlayerScripts) then
            return false, "system", kind
        end

        if hasExcludedPackageAncestor(instance, playerScripts)
            or hasExcludedPackageAncestor(instance, playerGui)
            or hasExcludedPackageAncestor(instance, backpack) then
            return false, "thirdParty", kind
        end

        if matchesStarterTemplate(instance, playerScripts, starterPlayerScripts)
            or matchesStarterTemplate(instance, playerGui, starterGui)
            or matchesStarterTemplate(instance, backpack, starterPack) then
            return true, kind
        end
        return false, "uncertain", kind
    end

    for _, player in ipairs(DecompilerPlayerSnapshot) do
        local character = player.Character
        if character and isDescendantOf(instance, character) then
            if player ~= DecompilerLocalPlayer then
                return false, "system", kind
            end
            local starterCharacterScripts = DecompilerStarterPlayer:FindFirstChild("StarterCharacterScripts")
            if hasExcludedPlayerSystemAncestor(instance, starterCharacterScripts) then
                return false, "system", kind
            end
            if hasExcludedPackageAncestor(instance, character) then
                return false, "thirdParty", kind
            end
            if matchesStarterTemplate(instance, character, starterCharacterScripts) then
                return true, kind
            end
            return false, "uncertain", kind
        end
    end

    if not GAME_SCRIPT_ROOT_SERVICES[serviceRoot.Name] then
        return false, "nonGame", kind
    end

    if hasExcludedPackageAncestor(instance, serviceRoot) then
        return false, "thirdParty", kind
    end

    local starterPlayer = DecompilerStarterPlayer
    local starterPlayerScripts = starterPlayer:FindFirstChild("StarterPlayerScripts")
    local starterCharacterScripts = starterPlayer:FindFirstChild("StarterCharacterScripts")
    if (starterPlayerScripts and isDescendantOf(instance, starterPlayerScripts)
        and hasExcludedPlayerSystemAncestor(instance, starterPlayerScripts))
        or (starterCharacterScripts and isDescendantOf(instance, starterCharacterScripts)
        and hasExcludedPlayerSystemAncestor(instance, starterCharacterScripts)) then
        return false, "system", kind
    end

    return true, kind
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

local function assessDecompiledSource(source, syntaxValidationOverride, syntaxValidationError)
	if type(source) ~= "string" then
		return "FAILED", "Decompiler returned a non-string result.", false
	end

	local trimmed = source:match("^%s*(.-)%s*$") or source
	local lowered = string.lower(maskLuaStringLiterals(trimmed))
	if trimmed == "" then
		return "FAILED", "Decompiler returned empty source.", false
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
			return "FAILED", trimmed, false
		end
	end

	local issues = {}
	local knownMarkers = {
		"-- failed to build cfg:",
		"-- failed to build ssa:",
		"-- failed to structure block:",
		"-- structureblock returned nil",
		"-- structureblock returned empty string",
		"-- recursive structureblock returned nil",
		"-- blocks[1] is nil",
		"-- auto-added end",
		"velox_diagnostic:",
		"velox_unsupported_opcode:",
		"velox_unverified_capture_map:",
		"velox_missing_child_proto:",
		"(not implemented)",
		"table reference removed",
		"ssa variable",
        "__velox_invalid_register",
	}
	for _, marker in ipairs(knownMarkers) do
		if lowered:find(marker, 1, true) then
			table_insert(issues, "Reconstruction marker detected: " .. marker)
		end
	end
    if lowered:find("_upval%d+") then
        table_insert(issues, "Reconstruction marker detected: unresolved upvalue reference")
    end

	local syntaxChecked = false
    if syntaxValidationOverride == true then
        syntaxChecked = true
    elseif syntaxValidationOverride == false then
        table_insert(issues, "Luau syntax validation failed: " .. tostring(syntaxValidationError or "unknown compiler error"))
    elseif type(loadstring) == "function" then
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
		return "PARTIAL", table_concat(issues, "\n"), syntaxChecked
	end
	if not syntaxChecked then
		return "PARTIAL", "Source was not syntax-validated.", false
	end
	return "SUCCESS", "Luau syntax validation passed; semantic equivalence is not guaranteed.", true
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
local function compactReportField(value, maxLength)
    local textValue = tostring(value or "")
    textValue = textValue:gsub("[\r\n\t]+", " "):gsub("%s%s+", " "):match("^%s*(.-)%s*$") or ""
    maxLength = tonumber(maxLength) or 220
    if #textValue > maxLength then
        textValue = textValue:sub(1, math.max(1, maxLength - 3)) .. "..."
    end
    return textValue
end

local function stripGeneratedSourceAnnotations(source)
    if type(source) ~= "string" then
        return ""
    end
    local cleaned = {}
    for line in (source .. "\n"):gmatch("(.-)\n") do
        local trimmed = line:match("^%s*(.-)%s*$") or line
        local generatedOnly = trimmed:match("^%-%-%s*VELOX_SOURCE_RECONSTRUCTION:")
            or trimmed:match("^%-%-%s*Debug names recovered:")
            or trimmed:match("^%-%-%s*VELOX_DIAGNOSTIC:")
            or trimmed:match("^%-%-%s*VELOX_UNVERIFIED_CAPTURE_MAP:")
            or trimmed:match("^%-%-%s*VELOX_MISSING_CHILD_PROTO:")
            or trimmed:match("^%-%-%s*%[DEBUG%]")
            or trimmed:match("^%-%-%s*VELOX_BACKEND:")
            or trimmed:match("^%-%-%s*upvalues:%s*%(")
            or trimmed:match("^%-%-%s*upvalues:%s*<")
            or trimmed:match("^%-%-%s*empty then body%s*$")
            or trimmed:match("^%-%-%s*empty else body%s*$")
            or trimmed:match("^%-%-%s*Failed to build CFG:")
            or trimmed:match("^%-%-%s*buildCFGFromProto returned")
            or trimmed:match("^%-%-%s*Failed to build SSA:")
            or trimmed:match("^%-%-%s*buildSSA returned")
            or trimmed:match("^%-%-%s*Failed to structure block:")
            or trimmed:match("^%-%-%s*structureBlock returned")
            or trimmed:match("^%-%-%s*blocks%[1%] is nil")
            or trimmed:match("^%-%-%s*recursive structureBlock returned")
            or trimmed:match("^%-%-%s*table_concat returned nil")
            or trimmed:match("^%-%-%s*proto is nil")
            or trimmed:match("^%-%-%s*No entry proto")
            or trimmed:match("^%-%-%s*No instructions or decompilation failed")
            or trimmed:match("^%-%-%s*VELOX_UNSUPPORTED_OPCODE:")
            or trimmed:match("^%-%-%s*Decompiler crashed internally:")
            or trimmed:match("^%-%-%s*Decompiler returned nil")
            or trimmed:match("^%-%-%s*failed to dump bytecode:")
            or trimmed:match("^%-%-%s*failed to disassemble bytecode:")
            or trimmed:match("^%-%-%s*.*failed reconstruction.*$")
            or trimmed:match("^%-%-%s*.*invalid constant.*$")
            or trimmed:match("^%-%-%s*.*reference removed.*$")
            or trimmed:match("^%-%-%s*userdata cannot be represented$")
            or trimmed:match("^%-%-%s*unknown type:")
        if not generatedOnly then
            line = line:gsub("%s+%-%-%[%[%s*captures:.-%]%]%s*$", "")
            cleaned[#cleaned + 1] = line
        end
    end
    return table.concat(cleaned, "\n"):gsub("\n%s*\n%s*\n+", "\n\n"):match("^%s*(.-)%s*$") or ""
end

local function buildIndividualSourceArtifact(source)
    return stripGeneratedSourceAnnotations(source)
end

local function readPerformanceMemory()
    local luaHeapMb = nil
    if type(collectgarbage) == "function" then
        local ok, value = pcall(collectgarbage, "count")
        if ok and type(value) == "number" then
            luaHeapMb = value / 1024
        end
    end

    local totalMemoryMb = nil
    local statsOk, statsService = pcall(function()
        return game:GetService("Stats")
    end)
    if statsOk and statsService then
        local valueOk, value = pcall(function()
            local getter = statsService.GetTotalMemoryUsageMb
            if type(getter) == "function" then
                return getter(statsService)
            end
            return nil
        end)
        if valueOk and type(value) == "number" then
            totalMemoryMb = value
        end
    end
    return luaHeapMb, totalMemoryMb
end

local function createPerformanceTelemetry()
    local telemetry = {
        frameSamples = 0,
        totalFrameSeconds = 0,
        maxFrameSeconds = 0,
        framesOver50ms = 0,
        luaHeapStartMb = nil,
        luaHeapCurrentMb = nil,
        luaHeapPeakMb = nil,
        totalMemoryStartMb = nil,
        totalMemoryCurrentMb = nil,
        totalMemoryPeakMb = nil,
        startedAt = os.clock(),
        lastMemorySampleAt = 0,
        connection = nil,
        unavailable = false,
    }

    local function sampleMemory()
        local luaHeapMb, totalMemoryMb = readPerformanceMemory()
        if luaHeapMb then
            telemetry.luaHeapCurrentMb = luaHeapMb
            telemetry.luaHeapPeakMb = math.max(telemetry.luaHeapPeakMb or luaHeapMb, luaHeapMb)
            telemetry.luaHeapStartMb = telemetry.luaHeapStartMb or luaHeapMb
        end
        if totalMemoryMb then
            telemetry.totalMemoryCurrentMb = totalMemoryMb
            telemetry.totalMemoryPeakMb = math.max(telemetry.totalMemoryPeakMb or totalMemoryMb, totalMemoryMb)
            telemetry.totalMemoryStartMb = telemetry.totalMemoryStartMb or totalMemoryMb
        end
        telemetry.lastMemorySampleAt = os.clock()
    end

    sampleMemory()
    local runServiceOk, runService = pcall(function()
        return game:GetService("RunService")
    end)
    if runServiceOk and runService then
        local connectOk, connection = pcall(function()
            return runService.Heartbeat:Connect(function(deltaTime)
                if not DecompilerState.running then
                    return
                end
                if type(deltaTime) == "number" and deltaTime > 0 then
                    telemetry.frameSamples += 1
                    telemetry.totalFrameSeconds += deltaTime
                    if deltaTime > telemetry.maxFrameSeconds then
                        telemetry.maxFrameSeconds = deltaTime
                    end
                    if deltaTime >= 0.05 then
                        telemetry.framesOver50ms += 1
                    end
                end
                local now = os.clock()
                if now - telemetry.lastMemorySampleAt >= 1.25 then
                    sampleMemory()
                    local fps = telemetry.totalFrameSeconds > 0
                        and telemetry.frameSamples / telemetry.totalFrameSeconds or 0
                    local averageMs = telemetry.frameSamples > 0
                        and (telemetry.totalFrameSeconds / telemetry.frameSamples) * 1000 or 0
                    DecompilerState.performanceSummary = string.format(
                        "%s | %.1f FPS avg | %.1f ms avg frame | Lua heap %s",
                        tostring(DecompilerSettings.performanceMode or "SAFE"),
                        fps,
                        averageMs,
                        telemetry.luaHeapCurrentMb and string.format("%.1f MB", telemetry.luaHeapCurrentMb) or "n/a"
                    )
                end
            end)
        end)
        if connectOk then
            telemetry.connection = connection
        else
            telemetry.unavailable = true
        end
    else
        telemetry.unavailable = true
    end

    return telemetry
end

local function finishPerformanceTelemetry(telemetry)
    if type(telemetry) ~= "table" then
        return nil
    end
    if telemetry.connection then
        pcall(function() telemetry.connection:Disconnect() end)
        telemetry.connection = nil
    end
    local luaHeapMb, totalMemoryMb = readPerformanceMemory()
    if luaHeapMb then
        telemetry.luaHeapCurrentMb = luaHeapMb
        telemetry.luaHeapPeakMb = math.max(telemetry.luaHeapPeakMb or luaHeapMb, luaHeapMb)
        telemetry.luaHeapStartMb = telemetry.luaHeapStartMb or luaHeapMb
    end
    if totalMemoryMb then
        telemetry.totalMemoryCurrentMb = totalMemoryMb
        telemetry.totalMemoryPeakMb = math.max(telemetry.totalMemoryPeakMb or totalMemoryMb, totalMemoryMb)
        telemetry.totalMemoryStartMb = telemetry.totalMemoryStartMb or totalMemoryMb
    end

    local elapsed = math.max(0, os.clock() - (telemetry.startedAt or os.clock()))
    local averageFrameMs = telemetry.frameSamples > 0
        and (telemetry.totalFrameSeconds / telemetry.frameSamples) * 1000 or 0
    local effectiveFps = telemetry.totalFrameSeconds > 0
        and telemetry.frameSamples / telemetry.totalFrameSeconds or 0
    return {
        elapsedSeconds = elapsed,
        frameSamples = telemetry.frameSamples,
        averageFrameMs = averageFrameMs,
        effectiveFps = effectiveFps,
        maxFrameMs = telemetry.maxFrameSeconds * 1000,
        framesOver50ms = telemetry.framesOver50ms,
        luaHeapStartMb = telemetry.luaHeapStartMb,
        luaHeapPeakMb = telemetry.luaHeapPeakMb,
        luaHeapEndMb = telemetry.luaHeapCurrentMb,
        totalMemoryStartMb = telemetry.totalMemoryStartMb,
        totalMemoryPeakMb = telemetry.totalMemoryPeakMb,
        totalMemoryEndMb = telemetry.totalMemoryCurrentMb,
        unavailable = telemetry.unavailable,
    }
end

local function formatMemoryMetric(value)
    return type(value) == "number" and string.format("%.1f MB", value) or "unavailable"
end

local function resetDecompilerStats()
    DecompilerState.instances = 0
    DecompilerState.skippedSystemRoots = 0
    DecompilerState.localScripts = 0
    DecompilerState.moduleScripts = 0
    DecompilerState.filteredScripts = 0
    DecompilerState.systemExcluded = 0
    DecompilerState.nonGameExcluded = 0
    DecompilerState.uncertainSkipped = 0
    DecompilerState.exported = 0
    DecompilerState.partials = 0
    DecompilerState.duplicates = 0
    DecompilerState.failures = 0
    DecompilerState.records = {}
    DecompilerState.performanceSummary = "Performance telemetry: initializing."
    DecompilerState.current = 0
    DecompilerState.total = 0
end

local function startAutoDecompile()
    if DecompilerState.running then
        return false, "A decompilation scan is already running."
    end

    buildDecompilerGui()
    applyPerformanceProfile(DecompilerSettings.performanceMode)

    Config.nativeBackendMode = DecompilerSettings.backendMode
    Config.enableAlternateRecovery = DecompilerSettings.enableAlternateRecovery == true
    Config.includePrototypeInspector = DecompilerSettings.includePrototypeInspector == true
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

        local workerArtifacts = {
            output = {}, partialOutput = {}, excludedDetails = {}, failures = {},
            disassemblyDiagnostics = {}, records = {}, failureReasonCounts = {},
            saved = false, finalText = nil, combinedSourceText = nil, combinedSourcePath = nil,
        }

        local workerOk, workerError = xpcall(function()
        local startedAt = os.clock()
        local performanceTelemetry = createPerformanceTelemetry()
        workerArtifacts.performanceTelemetry = performanceTelemetry
        local performanceMetrics = nil
        local targets = {}
        local output = workerArtifacts.output
        local partialOutput = workerArtifacts.partialOutput
        local excludedDetails = workerArtifacts.excludedDetails
        local failures = workerArtifacts.failures
        local disassemblyDiagnostics = workerArtifacts.disassemblyDiagnostics
        local records = workerArtifacts.records
        DecompilerState.records = records
        local failureReasonCounts = workerArtifacts.failureReasonCounts
        local prototypeSections = {}
        local artifactFolderAvailable = false
        if type(isfolder) == "function" then
            local folderOk, exists = pcall(isfolder, DecompilerSettings.artifactFolder)
            artifactFolderAvailable = folderOk and exists == true
        end
        if not artifactFolderAvailable and type(makefolder) == "function" then
            local folderOk = pcall(makefolder, DecompilerSettings.artifactFolder)
            artifactFolderAvailable = folderOk
        end

        local function sanitizeArtifactName(value)
            local safe = tostring(value or "script"):gsub("[^%w_%-]", "_")
            safe = safe:gsub("_+", "_")
            safe = safe:sub(1, 96)
            if safe == "" then safe = "script" end
            return safe
        end

        local function saveArtifact(fileName, payload)
            if type(writefile) ~= "function" then
                return false, "writefile() unavailable"
            end
            local path = fileName
            if artifactFolderAvailable then
                path = DecompilerSettings.artifactFolder .. "/" .. fileName
            else
                path = "VeloxDecompiler_V35_" .. fileName
            end
            local saved, saveError = pcall(writefile, path, payload)
            if not saved and artifactFolderAvailable then
                local fallbackPath = "VeloxDecompiler_V35_" .. fileName
                saved, saveError = pcall(writefile, fallbackPath, payload)
                if saved then path = fallbackPath end
            end
            if saved then
                return true, path
            end
            return false, tostring(saveError)
        end

        local function buildCombinedSourceText(validatedSections, partialSections, remotePaths)
            local sourceParts = {
                "VELOX HUB DECOMPILER V35 - RECONSTRUCTED SOURCE EXPORT",
                "Generated from client-visible bytecode; this is not the original source file.",
                "Syntax validation does not prove semantic equivalence or runtime behavior.",
                "",
                "REMOTES",
                "Client-visible RemoteEvent, RemoteFunction, and UnreliableRemoteEvent paths",
            }
            if type(remotePaths) == "table" and #remotePaths > 0 then
                for _, remotePath in ipairs(remotePaths) do
                    sourceParts[#sourceParts + 1] = remotePath
                end
            else
                sourceParts[#sourceParts + 1] = "No client-visible network remotes were found."
            end
            sourceParts[#sourceParts + 1] = ""
            if #validatedSections > 0 then
                sourceParts[#sourceParts + 1] = "VALIDATED (SYNTAX ONLY)"
                for _, section in ipairs(validatedSections) do
                    sourceParts[#sourceParts + 1] = section
                end
            end
            if #partialSections > 0 then
                sourceParts[#sourceParts + 1] = "PARTIAL / UNVERIFIED"
                for _, section in ipairs(partialSections) do
                    sourceParts[#sourceParts + 1] = section
                end
            end
            if #validatedSections == 0 and #partialSections == 0 then
                sourceParts[#sourceParts + 1] = "No source text was generated."
            end
            return table.concat(sourceParts, "\n")
        end

        local function countReason(reason)
            local text = tostring(reason or "Unspecified diagnostic")
            text = text:match("^([^\r\n]+)") or text

            text = text:gsub("^Proto %d+: ?", "")
            text = text:gsub("[Pp]roto %d+", "Proto #")
            text = text:gsub("%s+", " "):sub(1, 220)
            failureReasonCounts[text] = (failureReasonCounts[text] or 0) + 1
        end
        local successfulBytecode = {}
        local partialBytecode = {}
        local failedBytecode = {}
        local remotePaths = {}
        local remoteCount = 0
        local remotePathFailures = 0

        local okServiceRoots, serviceRoots = pcall(function()
            return game:GetChildren()
        end)
        if not okServiceRoots or type(serviceRoots) ~= "table" then
            DecompilerState.running = false
            updateDecompilerGui(
                "Inventory failed", 0, 0,
                "Could not enumerate client-visible service roots.",
                "ERROR"
            )
            error("Could not enumerate client-visible service roots: " .. tostring(serviceRoots))
        end

        local heavySystemRoots = {
            CoreGui = true,
            CorePackages = true,
            RobloxGui = true,
            PluginGuiService = true,
        }
        local skippedSystemRoots = 0
        local inventoryInstances = 0
        DecompilerState.instances = 0
        local playerSnapshotOk, playerSnapshot = pcall(function()
            return DecompilerPlayers:GetPlayers()
        end)
        DecompilerPlayerSnapshot = playerSnapshotOk and playerSnapshot or {}
        updateDecompilerGui(
            "Discovering",
            0,
            #serviceRoots,
            "Walking service roots incrementally; known heavy Roblox UI/package roots are skipped.",
            "SCANNING"
        )

        local inventorySliceStartedAt = os.clock()
        local lastInventoryUiUpdateAt = inventorySliceStartedAt

        local function processInventoryInstance(instance, scanGameScripts, rootName)
            inventoryInstances += 1
            DecompilerState.instances = inventoryInstances

            local remoteClassName = getRemoteClassName(instance)
            if remoteClassName then
                remoteCount += 1
                local remotePath = buildRemoteSourcePath(instance)
                if remotePath then
                    remotePaths[#remotePaths + 1] = remotePath
                else
                    remotePathFailures += 1
                end
            end

            if scanGameScripts then
                local classifyOk, eligible, classification, excludedKind = pcall(classifyGameSpecificInstance, instance)
                if not classifyOk then
                    local classifyError = eligible
                    eligible = false
                    classification = nil
                    excludedKind = "Script"
                    DecompilerState.filteredScripts += 1
                    DecompilerState.uncertainSkipped += 1
                    if DecompilerSettings.includeExcludedPaths and #excludedDetails < DecompilerSettings.maxExcludedDetails then
                        excludedDetails[#excludedDetails + 1] = string.format(
                            "-- [Script] %s | Excluded: classification error: %s",
                            getSafePath(instance), tostring(classifyError)
                        )
                    end
                end
                if eligible then
                    targets[#targets + 1] = {
                        instance = instance,
                        path = getSafePath(instance),
                        kind = classification,
                    }
                    if classification == "LocalScript" then
                        DecompilerState.localScripts += 1
                    elseif classification == "ModuleScript" then
                        DecompilerState.moduleScripts += 1
                    end
                elseif classification then
                    DecompilerState.filteredScripts += 1
                    if classification == "system" then
                        DecompilerState.systemExcluded += 1
                    elseif classification == "thirdParty" or classification == "nonGame" then
                        DecompilerState.nonGameExcluded += 1
                    elseif classification == "uncertain" then
                        DecompilerState.uncertainSkipped += 1
                    end

                    if DecompilerSettings.includeExcludedPaths and #excludedDetails < DecompilerSettings.maxExcludedDetails then
                        local reasonText = classification == "system" and "Roblox/system or other-player script"
                            or (classification == "thirdParty" and "Known package/vendor dependency root"
                            or (classification == "nonGame" and "Outside approved game client containers"
                            or "No matching Starter* source template; ownership uncertain"))
                        excludedDetails[#excludedDetails + 1] = string.format(
                            "-- [%s] %s | Excluded: %s",
                            excludedKind or "Script",
                            getSafePath(instance),
                            reasonText
                        )
                    end
                end
            else
                local className = instance.ClassName
                if className == "LocalScript" or className == "ModuleScript" then
                    DecompilerState.filteredScripts += 1
                    if rootName == "RobloxReplicatedStorage" then
                        DecompilerState.systemExcluded += 1
                    else
                        DecompilerState.nonGameExcluded += 1
                    end
                end
            end
        end

        for rootIndex, serviceRoot in ipairs(serviceRoots) do
            if DecompilerState.stopRequested then
                break
            end

            local rootName = "Unknown"
            pcall(function() rootName = serviceRoot.Name end)
            if heavySystemRoots[rootName] then
                skippedSystemRoots += 1
            else
                local rootOk, rootChildren = pcall(function()
                    return serviceRoot:GetChildren()
                end)
                if rootOk and type(rootChildren) == "table" then
                    local scanGameScripts = GAME_SCRIPT_ROOT_SERVICES[rootName] == true or rootName == "Players"
                    local pending = {}
                    -- Reverse insertion preserves natural child order during depth-first traversal.
                    for childIndex = #rootChildren, 1, -1 do
                        pending[#pending + 1] = rootChildren[childIndex]
                    end

                    while #pending > 0 do
                        if DecompilerState.stopRequested then
                            break
                        end

                        local instance = pending[#pending]
                        pending[#pending] = nil
                        processInventoryInstance(instance, scanGameScripts, rootName)

                        -- Incremental traversal avoids allocating one giant GetDescendants() array.
                        local childrenOk, children = pcall(function()
                            return instance:GetChildren()
                        end)
                        if childrenOk and type(children) == "table" then
                            for childIndex = #children, 1, -1 do
                                pending[#pending + 1] = children[childIndex]
                            end
                        else
                            DecompilerState.uncertainSkipped += 1
                            if DecompilerSettings.includeExcludedPaths and #excludedDetails < DecompilerSettings.maxExcludedDetails then
                                excludedDetails[#excludedDetails + 1] = "-- [Instance] " .. getSafePath(instance)
                                    .. " | Descendant traversal warning: " .. tostring(children)
                            end
                        end

                        local inventorySliceElapsed = os.clock() - inventorySliceStartedAt
                        if inventoryInstances % DecompilerSettings.inventoryYieldEvery == 0
                            or inventorySliceElapsed >= DecompilerSettings.frameBudgetSeconds then
                            local now = os.clock()
                            if now - lastInventoryUiUpdateAt >= DecompilerSettings.progressUpdateIntervalSeconds then
                                updateDecompilerGui(
                                    "Discovering",
                                    rootIndex,
                                    #serviceRoots,
                                    string.format(
                                        "Scanned %d instances; found %d candidate scripts and %d remotes.",
                                        inventoryInstances, #targets, remoteCount
                                    ),
                                    "SCANNING"
                                )
                                lastInventoryUiUpdateAt = now
                            end
                            task.wait()
                            inventorySliceStartedAt = os.clock()
                        end
                    end
                else
                    DecompilerState.uncertainSkipped += 1
                    if DecompilerSettings.includeExcludedPaths and #excludedDetails < DecompilerSettings.maxExcludedDetails then
                        excludedDetails[#excludedDetails + 1] = "-- [Service] " .. tostring(rootName)
                            .. " | Excluded: child enumeration failed: " .. tostring(rootChildren)
                    end
                end
            end

            updateDecompilerGui(
                "Discovering",
                rootIndex,
                #serviceRoots,
                string.format(
                    "Scanned service root %d/%d; %d instances inspected, %d scripts included.",
                    rootIndex, #serviceRoots, inventoryInstances, #targets
                ),
                "SCANNING"
            )
            if DecompilerSettings.interScriptYieldSeconds > 0 then
                task.wait(DecompilerSettings.interScriptYieldSeconds)
            else
                task.wait()
            end
        end

        DecompilerState.instances = inventoryInstances
        DecompilerState.skippedSystemRoots = skippedSystemRoots
        table.clear(DecompilerPlayerSnapshot)
        table.sort(targets, function(a, b)
            return a.path < b.path
        end)
        table.sort(remotePaths)

        DecompilerState.total = #targets
        updateDecompilerGui(
            "Decompiling",
            0,
            #targets,
            string.format(
                "Found %d game LocalScripts and %d game ModuleScripts; excluded system %d, non-game %d, uncertain %d.",
                DecompilerState.localScripts,
                DecompilerState.moduleScripts,
                DecompilerState.systemExcluded,
                DecompilerState.nonGameExcluded,
                DecompilerState.uncertainSkipped
            ),
            "SCANNING"
        )

        local decompileSliceStartedAt = os.clock()
        local lastProgressUpdateAt = os.clock()
        for index, item in ipairs(targets) do
            if DecompilerState.stopRequested then
                break
            end

            local bytecodeOk, rawBytecode = pcall(getRawBytecode, item.instance)
            if not bytecodeOk then
                rawBytecode = nil
            end
            local duplicatePath = nil
            local duplicateKind = nil
            local failureReason = nil
            local sourceText = nil
            local sourceSection = nil
            local resultStatus = nil
            local qualityReason = nil
            local syntaxChecked = false
            local coreDiagnostics = {}
            local artifactPaths = {}

            if rawBytecode and successfulBytecode[rawBytecode] then
                duplicatePath = successfulBytecode[rawBytecode]
                duplicateKind = "validated"
                DecompilerState.duplicates += 1
                resultStatus = "DUPLICATE_SKIPPED"
            elseif rawBytecode and partialBytecode[rawBytecode] then
                duplicatePath = partialBytecode[rawBytecode]
                duplicateKind = "partial"
                DecompilerState.duplicates += 1
                resultStatus = "DUPLICATE_SKIPPED"
            elseif rawBytecode and failedBytecode[rawBytecode] then
                duplicatePath = failedBytecode[rawBytecode].path
                duplicateKind = "failed"
                failureReason = failedBytecode[rawBytecode].reason
                DecompilerState.duplicates += 1
                resultStatus = "DUPLICATE_SKIPPED"
            else
                local artifactBase = string_format("%04d_%s_%s", index,
                    sanitizeArtifactName(item.kind), sanitizeArtifactName(item.path))
                if DecompilerSettings.exportRawBytecode and rawBytecode then
                    local saved, artifactPath = saveArtifact(artifactBase .. ".luau-bytecode", rawBytecode)
                    if saved then
                        artifactPaths[#artifactPaths + 1] = "bytecode=" .. artifactPath
                    else
                        artifactPaths[#artifactPaths + 1] = "bytecode-export-error=" .. tostring(artifactPath)
                    end
                end

                LastDecompileDiagnostics = nil
                local previousYieldCallback = Config.cooperativeYieldFn
                local previousInspectorFlag = Config.includePrototypeInspector
                local nextCooperativeYieldAt = os.clock() + DecompilerSettings.frameBudgetSeconds
                Config.includePrototypeInspector = DecompilerSettings.includePrototypeInspector == true
                Config.cooperativeYieldFn = function()
                    local now = os.clock()
                    if now >= nextCooperativeYieldAt then
                        task.wait()
                        nextCooperativeYieldAt = os.clock() + DecompilerSettings.frameBudgetSeconds
                    end
                end
                local callOk, result = pcall(decompileFunction, item.instance, nil, rawBytecode)
                Config.cooperativeYieldFn = previousYieldCallback
                Config.includePrototypeInspector = previousInspectorFlag
                coreDiagnostics = LastDecompileDiagnostics or {}
                if DecompilerSettings.includePrototypeInspector
                    and type(coreDiagnostics.prototypeReport) ~= "string" and rawBytecode then
                    local inspectOk, inspected = pcall(disassemble, rawBytecode)
                    if inspectOk and type(inspected) == "table" and type(inspected.protos) == "table" then
                        coreDiagnostics.prototypeReport = generatePrototypeReport(inspected)
                        coreDiagnostics.prototypeCount = #inspected.protos
                        coreDiagnostics.protoCount = inspected.protoCount or #inspected.protos
                        coreDiagnostics.bytecodeVersion = inspected.version
                        coreDiagnostics.encodingKey = inspected.encodingKey
                        coreDiagnostics.bytecodeBytes = #rawBytecode
                        coreDiagnostics.constantCount = 0
                        coreDiagnostics.localMetadataCount = 0
                        coreDiagnostics.upvalueMetadataCount = 0
                        coreDiagnostics.parserWarnings = coreDiagnostics.parserWarnings or {}
                        for _, inspectedProto in ipairs(inspected.protos) do
                            coreDiagnostics.constantCount += #(inspectedProto.constants or {})
                            coreDiagnostics.localMetadataCount += #(inspectedProto.locals or {})
                            coreDiagnostics.upvalueMetadataCount += #(inspectedProto.upvalues or {})
                            for _, warning in ipairs(inspectedProto.parseWarnings or {}) do
                                coreDiagnostics.parserWarnings[#coreDiagnostics.parserWarnings + 1] = string_format(
                                    "Proto %d: %s", inspectedProto.index or -1, tostring(warning))
                            end
                        end
                    end
                end
                if DecompilerSettings.includePrototypeInspector and type(coreDiagnostics.prototypeReport) == "string" then
                    prototypeSections[#prototypeSections + 1] = string_format("\n\n-- [%s] %s\n%s",
                        item.kind, item.path, coreDiagnostics.prototypeReport)
                end
                if DecompilerSettings.exportDisassembly and rawBytecode then
                    local disassemblyOk, disassemblyText = pcall(buildDisassemblyDiagnostic, rawBytecode)
                    if disassemblyOk and type(disassemblyText) == "string" then
                        local saved, artifactPath = saveArtifact(artifactBase .. ".disasm.txt", disassemblyText)
                        if saved then
                            artifactPaths[#artifactPaths + 1] = "disassembly=" .. artifactPath
                        else
                            artifactPaths[#artifactPaths + 1] = "disassembly-export-error=" .. tostring(artifactPath)
                        end
                    else
                        artifactPaths[#artifactPaths + 1] = "disassembly-error=" .. tostring(disassemblyText)
                    end
                end
                local quality = "FAILED"
                if not callOk then
                    failureReason = "Decompiler call error: " .. tostring(result)
                    resultStatus = "FAILED"
                else
                    quality, qualityReason, syntaxChecked = assessDecompiledSource(
                        result,
                        coreDiagnostics.syntaxValidated,
                        coreDiagnostics.syntaxValidationError
                    )
                    sourceText = result

                    if quality == "SUCCESS" and not coreDiagnostics.nativeBackendUsed then
                        local reconstructionWarning = nil
                        if #(coreDiagnostics.parserWarnings or {}) > 0 then
                            reconstructionWarning = coreDiagnostics.parserWarnings[1]
                        elseif #(coreDiagnostics.cfgWarnings or {}) > 0 then
                            reconstructionWarning = coreDiagnostics.cfgWarnings[1]
                        elseif type(coreDiagnostics.unknownOpcodes) == "table" then
                            for opcodeName, opcodeCount in pairs(coreDiagnostics.unknownOpcodes) do
                                reconstructionWarning = string.format("Unknown opcode %s encountered %d time(s).", tostring(opcodeName), tonumber(opcodeCount) or 0)
                                break
                            end
                        end
                        if reconstructionWarning then
                            quality = "PARTIAL"
                            qualityReason = "Velox reconstruction has unresolved parser/CFG diagnostics: " .. tostring(reconstructionWarning)
                        end
                    end
                    resultStatus = quality
                end

                if DecompilerSettings.exportIndividualSources and quality ~= "FAILED"
                    and type(sourceText) == "string" and sourceText ~= "" then
                    local sourceSuffix = quality == "SUCCESS" and ".luau" or ".partial.luau"
                    local saved, artifactPath = saveArtifact(artifactBase .. sourceSuffix, buildIndividualSourceArtifact(sourceText))
                    if saved then
                        artifactPaths[#artifactPaths + 1] = "source=" .. artifactPath
                    else
                        artifactPaths[#artifactPaths + 1] = "source-export-error=" .. tostring(artifactPath)
                    end
                end

                if failureReason or quality == "FAILED" then
                    failureReason = failureReason or qualityReason or "Decompiler failed without a reason."
                    DecompilerState.failures += 1
                    failures[#failures + 1] = string.format(
                        "[%s] %s | %s",
                        item.kind,
                        item.path,
                        compactReportField(failureReason, 320)
                    )
                    if rawBytecode then
                        failedBytecode[rawBytecode] = {
                            path = item.path,
                            reason = failureReason,
                        }
                    end
                    local diagnosticLines = {}
                    if coreDiagnostics.failureStage then
                        diagnosticLines[#diagnosticLines + 1] = "Failure stage: " .. tostring(coreDiagnostics.failureStage)
                    end
                    for _, warning in ipairs(coreDiagnostics.parserWarnings or {}) do
                        diagnosticLines[#diagnosticLines + 1] = "Parser: " .. tostring(warning)
                    end
                    for _, warning in ipairs(coreDiagnostics.cfgWarnings or {}) do
                        diagnosticLines[#diagnosticLines + 1] = "Reconstruction: " .. tostring(warning)
                    end
                    if #diagnosticLines == 0 then
                        diagnosticLines[1] = "No additional parser or reconstruction details were captured."
                    end
                    disassemblyDiagnostics[#disassemblyDiagnostics + 1] = string.format(
                        "\n\n-- [%s] %s\n-- Reason: %s\n-- Bytecode: %d bytes | version %s\n%s",
                        item.kind,
                        item.path,
                        failureReason,
                        tonumber(coreDiagnostics.bytecodeBytes) or (rawBytecode and #rawBytecode or 0),
                        tostring(coreDiagnostics.bytecodeVersion or "unknown"),
                        table.concat(diagnosticLines, "\n")
                    )
                elseif quality == "PARTIAL" then
                    DecompilerState.partials += 1
                    if rawBytecode then
                        partialBytecode[rawBytecode] = item.path
                    end
                    sourceSection = string.format(
                        "\n\n===== [%s] %s | PARTIAL =====\nIssue: %s\n\n%s",
                        item.kind,
                        item.path,
                        compactReportField(qualityReason, 320),
                        stripGeneratedSourceAnnotations(sourceText)
                    )
                    partialOutput[#partialOutput + 1] = sourceSection
                else
                    DecompilerState.exported += 1
                    if rawBytecode then
                        successfulBytecode[rawBytecode] = item.path
                    end
                    sourceSection = string.format(
                        "\n\n===== [%s] %s | VALIDATED =====\n\n%s",
                        item.kind,
                        item.path,
                        stripGeneratedSourceAnnotations(sourceText)
                    )
                    output[#output + 1] = sourceSection
                end
            end
            local recordStatus = resultStatus or "FAILED"
            if recordStatus == "SUCCESS" then
                recordStatus = "VALIDATED"
            end
            local syntaxStatus = "Not run"
            if resultStatus ~= "DUPLICATE_SKIPPED" then
                if syntaxChecked then
                    syntaxStatus = "Passed"
                elseif sourceText and (tostring(qualityReason):find("syntax validation failed", 1, true)
                    or tostring(qualityReason):find("syntax checker raised", 1, true)) then
                    syntaxStatus = "Failed"
                elseif sourceText and tostring(qualityReason):find("syntax validation unavailable", 1, true) then
                    syntaxStatus = "Unavailable"
                elseif sourceText and tostring(qualityReason):find("not syntax%-validated") then
                    syntaxStatus = "Unavailable"
                elseif sourceText then
                    syntaxStatus = "Unavailable / not confirmed"
                end
            end
            local record = {
                name = tostring(item.instance and item.instance.Name or "<unnamed>"),
                path = item.path,
                kind = item.kind,
                status = recordStatus,
                reason = (duplicatePath and ("Duplicate bytecode of " .. tostring(duplicatePath)))
                    or failureReason
                    or ((recordStatus == "PARTIAL" or recordStatus == "FAILED") and qualityReason or nil),
                sourceGenerated = coreDiagnostics and coreDiagnostics.sourceGenerated == true,
                sourceText = type(sourceText) == "string" and sourceText or nil,
                sourceSection = sourceSection,
                instanceRef = recordStatus == "PARTIAL" and item.instance or nil,
                rawBytecode = recordStatus == "PARTIAL" and type(rawBytecode) == "string" and rawBytecode or nil,
                syntaxStatus = syntaxStatus,
                recoveryAttempted = coreDiagnostics and coreDiagnostics.recoveryAttempted == true or false,
                recoverySelected = coreDiagnostics and coreDiagnostics.recoverySelected or nil,
                bytecodeBytes = coreDiagnostics and coreDiagnostics.bytecodeBytes or (rawBytecode and #rawBytecode or 0),
                bytecodeVersion = coreDiagnostics and coreDiagnostics.bytecodeVersion or nil,
                encodingKey = coreDiagnostics and coreDiagnostics.encodingKey or nil,
                protoCount = coreDiagnostics and coreDiagnostics.protoCount or nil,
                unknownOpcodes = coreDiagnostics and coreDiagnostics.unknownOpcodes or {},
                logicalInstructionCount = coreDiagnostics and coreDiagnostics.logicalInstructionCount or nil,
                instructionWordCount = coreDiagnostics and coreDiagnostics.instructionWordCount or nil,
                parserWarnings = coreDiagnostics and coreDiagnostics.parserWarnings or {},
                cfgWarnings = coreDiagnostics and coreDiagnostics.cfgWarnings or {},
                failureStage = coreDiagnostics and coreDiagnostics.failureStage or nil,
                backend = coreDiagnostics and coreDiagnostics.backend
                    or (coreDiagnostics and coreDiagnostics.nativeBackendUsed and "executor-native-fallback" or "velox-bytecode"),
                nativeBackendUsed = coreDiagnostics and coreDiagnostics.nativeBackendUsed == true or false,
                nativeBackendError = coreDiagnostics and coreDiagnostics.nativeBackendError or nil,
                nativeFallbackReason = coreDiagnostics and coreDiagnostics.nativeFallbackReason or nil,
                prototypeCount = coreDiagnostics and coreDiagnostics.prototypeCount or nil,
                constantCount = coreDiagnostics and coreDiagnostics.constantCount or nil,
                localMetadataCount = coreDiagnostics and coreDiagnostics.localMetadataCount or nil,
                upvalueMetadataCount = coreDiagnostics and coreDiagnostics.upvalueMetadataCount or nil,
                artifactPaths = artifactPaths or {},
            }
            records[#records + 1] = record
            if record.reason and record.status ~= "DUPLICATE_SKIPPED" then
                countReason(record.reason)
            end
            for _, warning in ipairs(record.parserWarnings) do countReason(warning) end
            for _, warning in ipairs(record.cfgWarnings) do countReason(warning) end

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

            local progressElapsed = os.clock() - lastProgressUpdateAt
            if index % DecompilerSettings.progressUpdateEvery == 0
                or progressElapsed >= DecompilerSettings.progressUpdateIntervalSeconds
                or index == #targets then
                updateDecompilerGui(
                    "Decompiling",
                    index,
                    #targets,
                    string.format(
                        "%s\nValidated: %d | Partial: %d | Failed: %d | Duplicates: %d | Excluded: %d",
                        activity,
                        DecompilerState.exported,
                        DecompilerState.partials,
                        DecompilerState.failures,
                        DecompilerState.duplicates,
                        DecompilerState.filteredScripts
                    ),
                    "SCANNING"
                )
                lastProgressUpdateAt = os.clock()
            end

            if os.clock() - decompileSliceStartedAt >= DecompilerSettings.frameBudgetSeconds
                or index == #targets then
                if DecompilerSettings.interScriptYieldSeconds > 0 then
                    task.wait(DecompilerSettings.interScriptYieldSeconds)
                else
                    task.wait()
                end
                decompileSliceStartedAt = os.clock()
            end
        end


        local postScanRecoveryAttempts = 0
        local postScanRecoveryAccepted = 0
        local postScanRecoveryRejected = 0
        local postScanRecoverySkipped = 0
        if DecompilerSettings.enablePostScanRecovery == true and not DecompilerState.stopRequested then
            local recoveryQueue = {}
            for _, record in ipairs(records) do
                if record.status == "PARTIAL" and record.backend == "velox-bytecode"
                    and record.sourceGenerated == true and record.instanceRef ~= nil
                    and type(record.rawBytecode) == "string" and record.rawBytecode ~= "" then
                    recoveryQueue[#recoveryQueue + 1] = record
                end
            end

            local maxRecoveryAttempts = math.max(0, math.floor(tonumber(DecompilerSettings.postScanRecoveryMaxAttempts) or 24))
            local recoveryLimit = math.min(#recoveryQueue, maxRecoveryAttempts)
            local previousBackendMode = Config.nativeBackendMode
            local previousAlternateRecovery = Config.enableAlternateRecovery
            local previousYieldCallback = Config.cooperativeYieldFn
            Config.nativeBackendMode = "velox"
            Config.enableAlternateRecovery = true

            updateDecompilerGui(
                "Post-scan recovery",
                0,
                recoveryLimit,
                string.format("Retrying up to %d partial Velox script(s) after the primary scan.", recoveryLimit),
                "RECOVERING"
            )

            local lastRecoveryProgressAt = os.clock()
            for recoveryIndex = 1, recoveryLimit do
                if DecompilerState.stopRequested then
                    break
                end
                local record = recoveryQueue[recoveryIndex]
                postScanRecoveryAttempts += 1
                record.postScanRecoveryAttempted = true

                local originalYieldAt = os.clock() + DecompilerSettings.frameBudgetSeconds
                Config.cooperativeYieldFn = function()
                    if os.clock() >= originalYieldAt then
                        task.wait()
                        originalYieldAt = os.clock() + DecompilerSettings.frameBudgetSeconds
                    end
                end

                LastDecompileDiagnostics = nil
                local retryOk, retrySource = pcall(
                    decompileFunction,
                    record.instanceRef,
                    nil,
                    record.rawBytecode
                )
                local retryDiagnostics = LastDecompileDiagnostics or {}

                local retryQuality = "FAILED"
                local retryReason = nil
                local retrySyntaxChecked = false
                if retryOk then
                    retryQuality, retryReason, retrySyntaxChecked = assessDecompiledSource(
                        retrySource,
                        retryDiagnostics.syntaxValidated,
                        retryDiagnostics.syntaxValidationError
                    )
                    if retryQuality == "SUCCESS" and retryDiagnostics.sourceGenerated == true then
                        if retryDiagnostics.failureStage ~= nil then
                            retryQuality = "PARTIAL"
                            retryReason = "Recovery still reports failure stage: " .. tostring(retryDiagnostics.failureStage)
                        elseif retryDiagnostics.nativeBackendUsed == true then
                            retryQuality = "PARTIAL"
                            retryReason = "Post-scan recovery unexpectedly selected a native backend; bytecode-only recovery was required."
                        elseif #(retryDiagnostics.parserWarnings or {}) > 0 then
                            retryQuality = "PARTIAL"
                            retryReason = "Parser warnings remain: " .. tostring(retryDiagnostics.parserWarnings[1])
                        elseif #(retryDiagnostics.cfgWarnings or {}) > 0 then
                            retryQuality = "PARTIAL"
                            retryReason = "Control-flow warnings remain: " .. tostring(retryDiagnostics.cfgWarnings[1])
                        elseif type(retryDiagnostics.unknownOpcodes) == "table" then
                            for opcodeName, opcodeCount in pairs(retryDiagnostics.unknownOpcodes) do
                                if (tonumber(opcodeCount) or 0) > 0 then
                                    retryQuality = "PARTIAL"
                                    retryReason = string.format("Unknown opcode %s encountered %d time(s).", tostring(opcodeName), tonumber(opcodeCount) or 0)
                                    break
                                end
                            end
                        end
                    elseif retryQuality == "SUCCESS" and retryDiagnostics.sourceGenerated ~= true then
                        retryQuality = "PARTIAL"
                        retryReason = "Recovery output did not confirm source generation."
                    end
                else
                    retryReason = "Post-scan recovery call error: " .. tostring(retrySource)
                end

                if retryOk and retryQuality == "SUCCESS" and type(retrySource) == "string"
                    and retrySource ~= "" and findUnresolvedReconstructionMarker(retrySource) == nil then
                    if type(record.sourceSection) == "string" then
                        local oldIndex = table.find(partialOutput, record.sourceSection)
                        if oldIndex then
                            table.remove(partialOutput, oldIndex)
                        end
                    end
                    local recoveredSection = string.format(
                        "\n\n===== [%s] %s | VALIDATED =====\n\n%s",
                        tostring(record.kind or "Script"),
                        tostring(record.path or "<unknown>"),
                        stripGeneratedSourceAnnotations(retrySource)
                    )
                    output[#output + 1] = recoveredSection
                    table.sort(output)

                    DecompilerState.partials = math.max(0, DecompilerState.partials - 1)
                    DecompilerState.exported += 1
                    record.status = "VALIDATED"
                    record.reason = nil
                    record.sourceText = retrySource
                    record.sourceSection = recoveredSection
                    record.syntaxStatus = retrySyntaxChecked and "Passed" or "Unavailable"
                    record.sourceGenerated = true
                    record.backend = tostring(retryDiagnostics.backend or "velox-bytecode")
                    record.nativeBackendUsed = retryDiagnostics.nativeBackendUsed == true
                    record.nativeBackendError = nil
                    record.nativeFallbackReason = nil
                    record.parserWarnings = retryDiagnostics.parserWarnings or {}
                    record.cfgWarnings = retryDiagnostics.cfgWarnings or {}
                    record.unknownOpcodes = retryDiagnostics.unknownOpcodes or {}
                    record.failureStage = retryDiagnostics.failureStage
                    record.recoverySelected = "post-scan alternate emission selected"
                    record.postScanRecoverySelected = "accepted"
                    postScanRecoveryAccepted += 1
                else
                    record.recoverySelected = "post-scan alternate emission rejected"
                    record.postScanRecoverySelected = compactReportField(retryReason or "Recovery output did not pass strict validation.", 220)
                    record.postScanRecoveryReason = record.postScanRecoverySelected
                    local originalIssue = tostring(record.reason or "Initial reconstruction remained partial.")
                    local updatedIssue = compactReportField(originalIssue .. " | Post-scan recovery: " .. record.postScanRecoveryReason, 320)
                    local previousSection = record.sourceSection
                    if type(previousSection) == "string" then
                        local previousIndex = table.find(partialOutput, previousSection)
                        if previousIndex then
                            table.remove(partialOutput, previousIndex)
                        end
                    end
                    record.sourceSection = string.format(
                        "\n\n===== [%s] %s | PARTIAL =====\nIssue: %s\n\n%s",
                        tostring(record.kind or "Script"),
                        tostring(record.path or "<unknown>"),
                        updatedIssue,
                        stripGeneratedSourceAnnotations(record.sourceText or "")
                    )
                    partialOutput[#partialOutput + 1] = record.sourceSection
                    postScanRecoveryRejected += 1
                end

                record.instanceRef = nil
                record.rawBytecode = nil
                local now = os.clock()
                if recoveryIndex == recoveryLimit or now - lastRecoveryProgressAt >= DecompilerSettings.progressUpdateIntervalSeconds then
                    updateDecompilerGui(
                        "Post-scan recovery",
                        recoveryIndex,
                        recoveryLimit,
                        string.format(
                            "Recovery %d/%d | accepted %d | rejected %d | remaining partial %d.",
                            recoveryIndex,
                            recoveryLimit,
                            postScanRecoveryAccepted,
                            postScanRecoveryRejected,
                            DecompilerState.partials
                        ),
                        "RECOVERING"
                    )
                    lastRecoveryProgressAt = now
                end
                if DecompilerSettings.interScriptYieldSeconds > 0 then
                    task.wait(DecompilerSettings.interScriptYieldSeconds)
                else
                    task.wait()
                end
            end

            if recoveryLimit < #recoveryQueue then
                postScanRecoverySkipped += #recoveryQueue - recoveryLimit
            end
            if postScanRecoveryAttempts < recoveryLimit then
                postScanRecoverySkipped += recoveryLimit - postScanRecoveryAttempts
            end
            Config.nativeBackendMode = previousBackendMode
            Config.enableAlternateRecovery = previousAlternateRecovery
            Config.cooperativeYieldFn = previousYieldCallback
        else
            for _, record in ipairs(records) do
                if record.status == "PARTIAL" then
                    record.instanceRef = nil
                    record.rawBytecode = nil
                end
            end
        end
        -- Release captured Instances and raw bytecode after deferred recovery to limit retained memory.
        for _, record in ipairs(records) do
            record.instanceRef = nil
            record.rawBytecode = nil
        end
        table.sort(partialOutput)

        local cancelled = DecompilerState.stopRequested
        local performanceMetrics = finishPerformanceTelemetry(performanceTelemetry)
        workerArtifacts.performanceMetrics = performanceMetrics
        if performanceMetrics then
            if performanceMetrics.unavailable or performanceMetrics.frameSamples == 0 then
                DecompilerState.performanceSummary = "Heartbeat telemetry unavailable or no samples."
            else
                DecompilerState.performanceSummary = string.format(
                    "%s | %.1f Heartbeat FPS est. | %.1f ms avg | peak %.1f ms | slow frames %d",
                    tostring(DecompilerSettings.performanceMode or "SAFE"),
                    performanceMetrics.effectiveFps,
                    performanceMetrics.averageFrameMs,
                    performanceMetrics.maxFrameMs,
                    performanceMetrics.framesOver50ms
                )
            end
        end
        local combinedSourcePath = nil
        if DecompilerSettings.exportCombinedSource then
            local combinedSourceText = buildCombinedSourceText(output, partialOutput, remotePaths)
            workerArtifacts.combinedSourceText = combinedSourceText
            local sourceSaved, sourcePathOrError = saveArtifact(DecompilerSettings.sourceOutputFile, combinedSourceText)
            if sourceSaved then
                combinedSourcePath = sourcePathOrError
                workerArtifacts.combinedSourcePath = sourcePathOrError
            else
                workerArtifacts.combinedSourceExportError = tostring(sourcePathOrError)
            end
        end
        local elapsedSeconds = math.max(0, os.clock() - startedAt)
        local generatedDate = os.date("%Y-%m-%d")
        local generatedTime = os.date("%H:%M:%S")
        local executorLabel = getExecutorLabel()
        local nativeBackendCount = 0
        local veloxBackendCount = 0
        for _, record in ipairs(records) do
            if record.nativeBackendUsed or tostring(record.backend or ""):find("executor-native", 1, true) then
                nativeBackendCount += 1
            elseif record.status ~= "DUPLICATE_SKIPPED" then
                veloxBackendCount += 1
            end
        end
        local partialSyntaxFailed = 0
        local partialSyntaxPassed = 0
        local partialSyntaxUnverified = 0
        local recoveryAttempts = 0
        local recoverySelections = 0
        for _, record in ipairs(records) do
            if record.status == "PARTIAL" then
                if record.syntaxStatus == "Failed" then
                    partialSyntaxFailed += 1
                elseif record.syntaxStatus == "Passed" then
                    partialSyntaxPassed += 1
                else
                    partialSyntaxUnverified += 1
                end
            end
            if record.recoveryAttempted then
                recoveryAttempts += 1
                if tostring(record.recoverySelected or ""):find("selected", 1, true) then
                    recoverySelections += 1
                end
            end
        end
        local overallStatus = cancelled and "Cancelled (partial results)"
            or ((DecompilerState.failures > 0 or DecompilerState.partials > 0)
                and "Completed with warnings" or "Completed")
        local report = {
            "VELOX HUB DECOMPILER V35",
            string.format("Run: %s %s | Executor: %s | Duration: %.2fs", generatedDate, generatedTime, executorLabel, elapsedSeconds),
            string.format("Status: %s | Backend mode: %s", overallStatus, tostring(DecompilerSettings.backendMode)),
            string.format("Scripts: %d total | %d LocalScripts | %d ModuleScripts",
                DecompilerState.localScripts + DecompilerState.moduleScripts,
                DecompilerState.localScripts,
                DecompilerState.moduleScripts),
            string.format("Results: %d validated | %d partial | %d failed | %d duplicates skipped",
                DecompilerState.exported, DecompilerState.partials, DecompilerState.failures, DecompilerState.duplicates),
            string.format("Partial breakdown: %d syntax failed | %d syntax passed with warnings | %d syntax unverified",
                partialSyntaxFailed, partialSyntaxPassed, partialSyntaxUnverified),
            string.format("In-decompile recovery: %d attempts | %d accepted | post-scan recovery: %s | %d attempts | %d accepted | %d rejected | %d skipped by limit",
                recoveryAttempts,
                recoverySelections,
                DecompilerSettings.enablePostScanRecovery and "ON" or "OFF",
                postScanRecoveryAttempts,
                postScanRecoveryAccepted,
                postScanRecoveryRejected,
                postScanRecoverySkipped),
            string.format("Backend usage: %d executor-native | %d Velox bytecode",
                nativeBackendCount, veloxBackendCount),
            string.format("Client-visible network remotes: %d discovered | %d paths listed | %d paths unavailable",
                remoteCount, #remotePaths, remotePathFailures),
            string.format("Performance: %s | inspected instances: %d | heavy system roots skipped: %d | inventory: incremental DFS",
                tostring(DecompilerSettings.performanceMode or "SAFE"),
                DecompilerState.instances,
                DecompilerState.skippedSystemRoots or 0),
            performanceMetrics and not performanceMetrics.unavailable and performanceMetrics.frameSamples > 0 and string.format(
                "Heartbeat telemetry: %d samples | effective %.1f FPS estimate | average %.2f ms | max %.2f ms | frames >=50ms: %d",
                performanceMetrics.frameSamples,
                performanceMetrics.effectiveFps,
                performanceMetrics.averageFrameMs,
                performanceMetrics.maxFrameMs,
                performanceMetrics.framesOver50ms
            ) or "Heartbeat telemetry: unavailable or no samples",
            performanceMetrics and string.format(
                "Memory telemetry: Lua heap start/peak/end %s / %s / %s | total memory start/peak/end %s / %s / %s",
                formatMemoryMetric(performanceMetrics.luaHeapStartMb),
                formatMemoryMetric(performanceMetrics.luaHeapPeakMb),
                formatMemoryMetric(performanceMetrics.luaHeapEndMb),
                formatMemoryMetric(performanceMetrics.totalMemoryStartMb),
                formatMemoryMetric(performanceMetrics.totalMemoryPeakMb),
                formatMemoryMetric(performanceMetrics.totalMemoryEndMb)
            ) or "Memory telemetry: unavailable",
            string.format("Filtered (enumerated scripts): %d system | %d package/non-game | %d uncertain",
                DecompilerState.systemExcluded, DecompilerState.nonGameExcluded, DecompilerState.uncertainSkipped),
            "Verification: syntax and reconstruction checks; semantic equivalence and runtime behavior are not verified.",
            (DecompilerSettings.exportCombinedSource or DecompilerSettings.exportIndividualSources)
                and "Source output is exported separately unless source embedding is enabled."
                or "Source export is disabled; enable combined or individual source export to save reconstructed code.",
            string.format("Exports: combined source %s | individual source %s | embed source in report %s | raw bytecode %s | disassembly %s",
                DecompilerSettings.exportCombinedSource and "ON" or "OFF",
                DecompilerSettings.exportIndividualSources and "ON" or "OFF",
                DecompilerSettings.includeSourceInReport and "ON" or "OFF",
                DecompilerSettings.exportRawBytecode and "ON" or "OFF",
                DecompilerSettings.exportDisassembly and "ON" or "OFF"),
            ""
        }
        if combinedSourcePath then
            report[#report + 1] = "Source file: " .. tostring(combinedSourcePath)
        end
        if workerArtifacts.combinedSourceExportError then
            report[#report + 1] = "Source export error: " .. compactReportField(workerArtifacts.combinedSourceExportError, 220)
        end
        report[#report + 1] = ""
        report[#report + 1] = "SCRIPT DIAGNOSTICS"

        for _, record in ipairs(records) do
            local issue = record.reason
            if record.nativeFallbackReason and record.nativeFallbackReason ~= "" then
                issue = "native fallback used: " .. tostring(record.nativeFallbackReason)
            elseif record.nativeBackendError and record.nativeBackendError ~= "" and (not issue or issue == "") then
                issue = "native fallback unavailable: " .. tostring(record.nativeBackendError)
            end
            if (not issue or issue == "") and #(record.parserWarnings or {}) > 0 then
                issue = record.parserWarnings[1]
            end
            if (not issue or issue == "") and #(record.cfgWarnings or {}) > 0 then
                issue = record.cfgWarnings[1]
            end
            local summary = string.format("[%s] %s %s | syntax: %s | backend: %s | %d bytes",
                tostring(record.status or "UNKNOWN"),
                tostring(record.kind or "Script"),
                tostring(record.path or "<unknown>"),
                tostring(record.syntaxStatus or "unknown"),
                tostring(record.backend or "velox-bytecode"),
                tonumber(record.bytecodeBytes) or 0)
            if issue and issue ~= "" then
                summary = summary .. " | " .. compactReportField(issue, 240)
            elseif record.nativeFallbackReason then
                summary = summary .. " | native fallback: " .. compactReportField(record.nativeFallbackReason, 180)
            end
            if record.recoveryAttempted then
                summary = summary .. " | in-decompile recovery: " .. compactReportField(record.recoverySelected or "attempted", 120)
            end
            if record.postScanRecoveryAttempted then
                summary = summary .. " | post-scan recovery: " .. compactReportField(record.postScanRecoverySelected or "attempted", 120)
            end
            report[#report + 1] = summary
        end

        if DecompilerSettings.includeSourceInReport and #output > 0 then
            report[#report + 1] = ""
            report[#report + 1] = "VALIDATED SOURCE (SYNTAX ONLY)"
            for _, section in ipairs(output) do
                report[#report + 1] = section
            end
        end

        if DecompilerSettings.includeSourceInReport and #partialOutput > 0 then
            report[#report + 1] = ""
            report[#report + 1] = "PARTIAL / UNVERIFIED SOURCE"
            for _, section in ipairs(partialOutput) do
                report[#report + 1] = section
            end
        end

        if #failures > 0 then
            report[#report + 1] = ""
            report[#report + 1] = "FAILURES"
            for _, failure in ipairs(failures) do
                report[#report + 1] = failure
            end
        end

        if DecompilerSettings.includePrototypeInspector and #prototypeSections > 0 then
            report[#report + 1] = ""
            report[#report + 1] = "PROTOTYPE INSPECTOR"
            for _, section in ipairs(prototypeSections) do
                report[#report + 1] = section
            end
        end

        if DecompilerSettings.includeVerboseDiagnostics then
            if #disassemblyDiagnostics > 0 then
                report[#report + 1] = ""
                report[#report + 1] = "VERBOSE BYTECODE DIAGNOSTICS"
                for _, section in ipairs(disassemblyDiagnostics) do
                    report[#report + 1] = section
                end
            end
            if DecompilerSettings.includeExcludedPaths and #excludedDetails > 0 then
                report[#report + 1] = ""
                report[#report + 1] = "EXCLUDED SCRIPT PATHS"
                for _, detail in ipairs(excludedDetails) do
                    report[#report + 1] = detail
                end
            end
        end

        local finalText = table.concat(report, "\n")

        DecompilerState.lastOutput = finalText
        workerArtifacts.finalText = finalText
        updateDecompilerGui(
            "Saving",
            DecompilerState.current,
            DecompilerState.total,
            "Saving " .. DecompilerSettings.outputFile .. "...",
            "SCANNING"
        )

        local saveOk, saveError = pcall(writefile, DecompilerSettings.outputFile, finalText)
        DecompilerState.running = false

        if saveOk then
            workerArtifacts.saved = true
        end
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

        if DecompilerUI.renderReportPage then
            local renderOk, renderError = pcall(DecompilerUI.renderReportPage, 1)
            if not renderOk then
                warn("[Velox Decompiler] Could not refresh report viewer: " .. tostring(renderError))
            end
        end

        updateDecompilerGui(
            cancelled and "Cancelled" or "Complete",
            DecompilerState.current,
            DecompilerState.total,
            string.format(
                "Saved report %s (%d characters) in %.2fs. Syntax-validated: %d | Partial: %d | Failed: %d | Source: %s.",
                DecompilerSettings.outputFile,
                #finalText,
                elapsedSeconds,
                DecompilerState.exported,
                DecompilerState.partials,
                DecompilerState.failures,
                combinedSourcePath or (DecompilerSettings.exportCombinedSource and "export failed" or "disabled")
            ),
            cancelled and "CANCELLED" or "COMPLETE"
        )

        print(string.format(
            "[Velox Hub Decompiler V35] %s in %.2fs | executor: %s | validated: %d | partial: %d | duplicates: %d | failures: %d | excluded system/non-game/uncertain: %d/%d/%d | file: %s",
            overallStatus,
            elapsedSeconds,
            executorLabel,
            DecompilerState.exported,
            DecompilerState.partials,
            DecompilerState.duplicates,
            DecompilerState.failures,
            DecompilerState.systemExcluded,
            DecompilerState.nonGameExcluded,
            DecompilerState.uncertainSkipped,
            DecompilerSettings.outputFile
        ))
        end, function(err)
            local message = tostring(err)
            if type(debug) == "table" and type(debug.traceback) == "function" then
                return debug.traceback(message, 2)
            end
            return message
        end)

        if not workerOk then
            DecompilerState.running = false
            if workerArtifacts.performanceTelemetry then
                pcall(finishPerformanceTelemetry, workerArtifacts.performanceTelemetry)
            end
            Config.cooperativeYieldFn = nil
            Config.nativeBackendMode = DecompilerSettings.backendMode or "fallback"
            Config.enableAlternateRecovery = DecompilerSettings.enableAlternateRecovery == true
            Config.includePrototypeInspector = DecompilerSettings.includePrototypeInspector == true
            local message = tostring(workerError)
            if not workerArtifacts.saved and type(writefile) == "function" then
                local emergencyText = workerArtifacts.finalText
                if type(emergencyText) ~= "string" or emergencyText == "" then
                    local emergency = {
                        "-- Velox Hub Decompiler V35",
                        "-- Decompilation Status: Interrupted by worker error",
                        "-- Worker error: " .. message,
                        string.format("-- Validated: %d | Partial: %d | Failed: %d | Duplicates: %d",
                            DecompilerState.exported, DecompilerState.partials, DecompilerState.failures, DecompilerState.duplicates),
                        "--",
                        "-- Completed syntax-validated source",
                    }
                    for _, section in ipairs(workerArtifacts.output) do emergency[#emergency + 1] = section end
                    emergency[#emergency + 1] = "-- Completed partial source"
                    for _, section in ipairs(workerArtifacts.partialOutput) do emergency[#emergency + 1] = section end
                    emergency[#emergency + 1] = "-- Completed failures"
                    for _, section in ipairs(workerArtifacts.failures) do emergency[#emergency + 1] = section end
                    emergency[#emergency + 1] = "-- Worker stopped before the full diagnostic report could be assembled."
                    emergencyText = table.concat(emergency, "\n")
                end
                local emergencySaveOk, emergencySaveError = pcall(writefile, DecompilerSettings.outputFile, emergencyText)
                if emergencySaveOk then
                    workerArtifacts.saved = true
                    DecompilerState.lastOutput = emergencyText
                    pcall(function()
                        if DecompilerUI.renderReportPage then DecompilerUI.renderReportPage(1) end
                    end)
                else
                    warn("[Velox Decompiler] Emergency export failed: " .. tostring(emergencySaveError))
                end
            end
            pcall(
                updateDecompilerGui,
                "Worker error",
                DecompilerState.current,
                DecompilerState.total,
                message,
                "ERROR"
            )
            warn("[Velox Decompiler] Scan worker failed: " .. message)
        end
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
        "V35: frame/memory telemetry, deferred partial recovery, cooperative yielding, incremental inventory, and live source inspection.",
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
