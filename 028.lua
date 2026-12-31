-- Velox Hub Decompiler V36 Final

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
    opcodeMeta = nil,
    fastcallNames = nil,
    debugMode = false,
    nativeBackendMode = "fallback",
    cooperativeYieldFn = nil,
    enableAlternateRecovery = false,
    includePrototypeInspector = false,
}

-- Single-line quoted literal (no backslash-newline continuations).
local QUOTE_ESCAPES = {["\\"] = "\\\\", ["\""] = "\\\"", ["\n"] = "\\n", ["\r"] = "\\r", ["\t"] = "\\t"}
local function quoteString(value)
    local escaped = tostring(value):gsub('[%c\\"]', function(char)
        return QUOTE_ESCAPES[char] or string.format("\\%03d", string.byte(char))
    end)
    return '"' .. escaped .. '"'
end

local function cooperativeCheckpoint()
    local callback = Config.cooperativeYieldFn
    if type(callback) == "function" then
        callback()
    end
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
Config.fastcallNames = defaultFastcallNames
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
		return quoteString(c.value)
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
			return quoteString(s)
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
				parts[#parts + 1] = "__velox_unresolved_K[" .. tostring(p) .. "]"
			end
		end
		if count >= 2 then
			local p = bit_band(bit_rshift(auxWord, 10), 0x3FF)
			local s = resolveConstString(constants, p)
			if s and s ~= "" then
				parts[#parts + 1] = s
			else
				parts[#parts + 1] = "__velox_unresolved_K[" .. tostring(p) .. "]"
			end
		end
		if count >= 3 then
			local p = bit_band(auxWord, 0x3FF)
			local s = resolveConstString(constants, p)
			if s and s ~= "" then
				parts[#parts + 1] = s
			else
				parts[#parts + 1] = "__velox_unresolved_K[" .. tostring(p) .. "]"
			end
		end
		return table_concat(parts, ".")
	end
	if n == "LOADKX" then
		local s = resolveConstString(constants, auxWord)
		return s and quoteString(s) or ("__velox_unresolved_K[" .. tostring(auxWord) .. "]")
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
			ref = s and quoteString(s) or ("__velox_unresolved_K[" .. tostring(idx) .. "]")
		elseif n == "JUMPXEQKN" then
			local c = constants and constants[idx + 1]
			ref = (c and c.type == "number") and tostring(c.value) or ("__velox_unresolved_K[" .. tostring(idx) .. "]")
		else
			ref = "__velox_unresolved_K[" .. tostring(idx) .. "]"
		end
		return ref .. " not=" .. tostring(notFlag)
	end
	if n == "GETUDATAKS" or n == "SETUDATAKS" or n == "NAMECALLUDATA" then
		local kv = bit_band(auxWord, 0xFFFF)
		local slot = bit_rshift(auxWord, 16)
		local s = resolveConstString(constants, kv)
		local ref = s and quoteString(s) or ("__velox_unresolved_K[" .. tostring(kv) .. "]")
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
	return "_G[" .. quoteString(s or "") .. "]"
end
local UNRESOLVED_CONSTANT = "nil --[[velox_unresolved_constant]]"
local function numberLiteral(value)
    if value ~= value then return "(0/0)" end
    if value == math.huge then return "(1/0)" end
    if value == -math.huge then return "(-1/0)" end
    local text = tostring(value)
    if tonumber(text) ~= value then text = string.format("%.17g", value) end
    return text
end

-- Luau source for a parsed constant, or nil when it has no literal form.
local function constantLiteral(entry)
    if not entry then return nil end
    local kind, value = entry.type, entry.value
    if kind == "string" then
        return quoteString(value)
    elseif kind == "number" then
        return numberLiteral(value)
    elseif kind == "boolean" then
        return value and "true" or "false"
    elseif kind == "nil" then
        return "nil"
    elseif kind == "integer" then
        -- Luau's 64-bit integer type has no portable literal; keep the value, flag the type.
        return numberLiteral(value) .. " --[[velox_unresolved_constant: integer type]]"
    elseif kind == "vector" and type(value) == "table" then
        return "Vector3.new(" .. numberLiteral(value[1] or 0) .. ", " .. numberLiteral(value[2] or 0)
            .. ", " .. numberLiteral(value[3] or 0) .. ")"
    elseif kind == "import" and type(value) == "string" and value ~= "" then
        return value
    end
    return nil
end

-- DUPTABLE templates: key-only shapes just presize the table; constant pairs carry values.
local function tableTemplateLiteral(entry)
    if entry.type == "table" then return "{}" end
    local items = {}
    for _, pair in ipairs(entry.value) do
        local key, value = pair.key, pair.value
        if value and value.type ~= "nil" then
            local literal = constantLiteral(value) or UNRESOLVED_CONSTANT
            if key and key.type == "string" and isValidIdentifier(key.value) then
                items[#items + 1] = key.value .. " = " .. literal
            else
                items[#items + 1] = "[" .. (constantLiteral(key) or UNRESOLVED_CONSTANT) .. "] = " .. literal
            end
        end
    end
    return "{" .. table.concat(items, ", ") .. "}"
end

local function formatFieldAccess(base, key)
	if isValidIdentifier(key) then
		return base .. "." .. key
	end
	return base .. "[" .. quoteString(key or "") .. "]"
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
		return reg(B) .. "[" .. reg(C) .. "] = " .. reg(A)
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
		return "if " .. reg(A) .. " == " .. reg(bit_band(auxWord or 0, 0xFF)) .. " then"
	elseif n == "JUMPIFNOTEQ" then
		return "if " .. reg(A) .. " ~= " .. reg(bit_band(auxWord or 0, 0xFF)) .. " then"
	elseif n == "JUMPIFLE" then
		return "if " .. reg(A) .. " <= " .. reg(bit_band(auxWord or 0, 0xFF)) .. " then"
	elseif n == "JUMPIFLT" then
		return "if " .. reg(A) .. " < " .. reg(bit_band(auxWord or 0, 0xFF)) .. " then"
	elseif n == "JUMPIFNOTLE" then
		return "if " .. reg(A) .. " > " .. reg(bit_band(auxWord or 0, 0xFF)) .. " then"
	elseif n == "JUMPIFNOTLT" then
		return "if " .. reg(A) .. " >= " .. reg(bit_band(auxWord or 0, 0xFF)) .. " then"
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
local math_min = math.min
-- Control-flow reconstruction. Luau lays compiled code out in source order: branches jump
-- forward, loops close with a backward jump, and for-loops use dedicated prep/loop pairs.
-- Every reachable block must be emitted exactly once; anything that does not fit these
-- shapes is listed in bytecode order with a diagnostic instead of being guessed at.
local CONTROL_KINDS = {
    JUMP = "jump", JUMPX = "jump", JUMPBACK = "jump",
    JUMPIF = "cond", JUMPIFNOT = "cond", JUMPIFEQ = "cond", JUMPIFLE = "cond", JUMPIFLT = "cond",
    JUMPIFNOTEQ = "cond", JUMPIFNOTLE = "cond", JUMPIFNOTLT = "cond",
    JUMPXEQKNIL = "cond", JUMPXEQKB = "cond", JUMPXEQKN = "cond", JUMPXEQKS = "cond",
    FORNPREP = "fornprep", FORNLOOP = "fornloop", FORGLOOP = "forgloop",
    FORGPREP = "forgprep", FORGPREP_INEXT = "forgprep", FORGPREP_NEXT = "forgprep",
    RETURN = "return", CMPPROTO = "unsupported",
}
local MAX_STRUCTURE_DEPTH = 120

local function negatedPair(positive, negative)
    return {expr = positive}, {expr = negative}
end

-- Condition trees: leaves carry both polarities so negation never needs extra `not`s.
local function negate(node)
    if node == true or node == false then
        return not node
    elseif node.op then
        return {op = node.op == "and" and "or" or "and", left = negate(node.left), right = negate(node.right)}
    end
    return {positive = node.negative, negative = node.positive}
end

local function render(node, parentOp)
    if not node.op then return node.positive end
    local text = render(node.left, node.op) .. " " .. node.op .. " " .. render(node.right, node.op)
    if parentOp == "and" and node.op == "or" then
        return "(" .. text .. ")"
    end
    return text
end

local function andNode(left, right) return {op = "and", left = left, right = right} end
local function orNode(left, right) return {op = "or", left = left, right = right} end

local function sameCondition(a, b)
    if a == true or a == false or b == true or b == false then return a == b end
    return render(a) == render(b)
end

-- The truth value of "if condition then whenTrue else whenFalse".
local function choose(condition, whenTrue, whenFalse)
    if sameCondition(whenTrue, whenFalse) then return whenTrue end
    if whenTrue == true then
        if whenFalse == false then return condition end
        return orNode(condition, whenFalse)
    elseif whenTrue == false then
        if whenFalse == true then return negate(condition) end
        return andNode(negate(condition), whenFalse)
    elseif whenFalse == true then
        return orNode(negate(condition), whenTrue)
    elseif whenFalse == false then
        return andNode(condition, whenTrue)
    end
    if whenFalse.op == "or" and sameCondition(whenFalse.right, whenTrue) then
        return orNode(andNode(negate(condition), whenFalse.left), whenTrue)
    elseif whenTrue.op == "or" and sameCondition(whenTrue.right, whenFalse) then
        return orNode(andNode(condition, whenTrue.left), whenFalse)
    elseif whenFalse.op == "and" and sameCondition(whenFalse.right, whenTrue) then
        return andNode(orNode(condition, whenFalse.left), whenTrue)
    elseif whenTrue.op == "and" and sameCondition(whenTrue.right, whenFalse) then
        return andNode(orNode(negate(condition), whenTrue.left), whenFalse)
    end
    return orNode(andNode(condition, whenTrue), andNode(negate(condition), whenFalse))
end

-- Returns (jumpCondition, fallCondition) for one conditional branch.
local function branchCondition(block, api, inlined)
    local term = block.term
    local name = term.insn.name
    local function operand(register)
        return inlined and inlined[register] or api.reg(register, term)
    end
    local first = operand(term.insn.A or 0)
    local aux = term.aux or 0
    if name == "JUMPIF" then
        return negatedPair(first, "not " .. first)
    elseif name == "JUMPIFNOT" then
        return negatedPair("not " .. first, first)
    elseif name:sub(1, 8) == "JUMPXEQK" then
        local literal = "nil"
        if name == "JUMPXEQKB" then
            literal = bit_band(aux, 1) ~= 0 and "true" or "false"
        elseif name ~= "JUMPXEQKNIL" then
            literal = api.constant(bit_band(aux, 0x00FFFFFF))
        end
        local equal, unequal = first .. " == " .. literal, first .. " ~= " .. literal
        if bit_rshift(aux, 31) ~= 0 then
            return negatedPair(unequal, equal)
        end
        return negatedPair(equal, unequal)
    end
    local second = operand(bit_band(aux, 0xFF))
    if name == "JUMPIFEQ" then
        return negatedPair(first .. " == " .. second, first .. " ~= " .. second)
    elseif name == "JUMPIFNOTEQ" then
        return negatedPair(first .. " ~= " .. second, first .. " == " .. second)
    end
    local operator = (name == "JUMPIFLE" or name == "JUMPIFNOTLE") and " <= " or " < "
    local plain = first .. operator .. second
    local inverted = "not (" .. plain .. ")"
    if name == "JUMPIFNOTLE" or name == "JUMPIFNOTLT" then
        return negatedPair(inverted, plain)
    end
    return negatedPair(plain, inverted)
end

-- Folds a chain of condition blocks into "control reaches truePc" as one expression.
local function composeChain(members, inlined, truePc, falsePc, api)
    local values = {}
    local function valueAt(pc)
        if pc == truePc then return true end
        if pc == falsePc then return false end
        return values[pc]
    end
    for index = #members, 1, -1 do
        local member = members[index]
        local jump, fall = branchCondition(member, api, inlined[index])
        local leaf = {positive = jump.expr, negative = fall.expr}
        local following = members[index + 1] and members[index + 1].startPc or member.nextPc
        values[member.startPc] = choose(leaf, valueAt(member.target), valueAt(following))
    end
    return values[members[1].startPc]
end

-- Register liveness. Folding a condition block into an `and`/`or` expression drops its
-- assignments, which is only correct when nothing reads those registers afterwards.
-- Reads are over-estimated and writes under-estimated, so any doubt keeps the statement.
local function newInlineCheck(blocks)
    local writesA, readsA, unary, binary, noEffect = {}, {}, {}, {}, {}
    local function mark(set, names)
        for name in names:gmatch("%S+") do set[name] = true end
    end
    mark(writesA, "LOADNIL LOADB LOADN LOADK LOADKX GETGLOBAL GETUPVAL GETIMPORT NEWCLOSURE DUPCLOSURE NEWTABLE DUPTABLE")
    mark(readsA, "SETGLOBAL SETUPVAL JUMPIF JUMPIFNOT JUMPXEQKNIL JUMPXEQKB JUMPXEQKN JUMPXEQKS CMPPROTO")
    mark(unary, "MOVE NOT MINUS LENGTH GETTABLEKS GETTABLEN ADDK SUBK MULK DIVK MODK POWK IDIVK ANDK ORK GETUDATAKS")
    mark(binary, "GETTABLE ADD SUB MUL DIV MOD POW IDIV AND OR")
    mark(noEffect, "NOP BREAK COVERAGE CLOSEUPVALS JUMP JUMPBACK JUMPX PREPVARARGS NATIVECALL "
        .. "FASTCALL FASTCALL1 FASTCALL2 FASTCALL2K FASTCALL3 FASTPCALL")

    local liveIn, captured

    -- `top` is the first register of the pending variable-length result, or nil.
    local function effects(data, top, read, write)
        local insn = data.insn
        local name = insn.name
        local A, B, C = insn.A or 0, insn.B or 0, insn.C or 0
        local function readRange(first, last)
            for register = first, last do read(register) end
        end
        if writesA[name] then
            write(A)
        elseif readsA[name] then
            read(A)
        elseif unary[name] then
            read(B) write(A)
        elseif binary[name] then
            read(B) read(C) write(A)
        elseif name == "SETTABLE" then
            read(A) read(B) read(C)
        elseif name == "SETTABLEKS" or name == "SETTABLEN" or name == "SETUDATAKS" then
            read(A) read(B)
        elseif name == "SUBRK" or name == "DIVRK" then
            read(C) write(A)
        elseif name == "CONCAT" then
            readRange(B, C) write(A)
        elseif name == "NAMECALL" or name == "NAMECALLUDATA" then
            read(B) write(A) write(A + 1)
        elseif name == "CALL" or name == "CALLFB" then
            readRange(A, B == 0 and (top or 254) or (A + B - 1))
            for register = A, A + C - 2 do write(register) end
        elseif name == "RETURN" then
            readRange(A, B == 0 and (top or 254) or (A + B - 2))
        elseif name == "SETLIST" then
            read(A)
            readRange(B, C == 0 and (top or 254) or (B + C - 2))
        elseif name == "GETVARARGS" then
            for register = A, A + B - 2 do write(register) end
        elseif name == "FORNPREP" or name == "FORNLOOP" or name == "FORGLOOP"
            or name == "FORGPREP" or name == "FORGPREP_INEXT" or name == "FORGPREP_NEXT" then
            readRange(A, A + 2)
        elseif name == "CAPTURE" then
            if A == 0 or A == 1 then read(B) end
        elseif name == "NEWCLASSMEMBER" then
            read(A) read(C)
        elseif name == "JUMPIFEQ" or name == "JUMPIFNOTEQ" or name == "JUMPIFLE" or name == "JUMPIFLT"
            or name == "JUMPIFNOTLE" or name == "JUMPIFNOTLT" then
            read(A) read(bit_band(data.aux or 0, 0xFF))
        elseif not noEffect[name] then
            readRange(0, 254)
        end
    end

    local function walk(block, read, write)
        local top = nil
        for _, data in ipairs(block.instructions) do
            effects(data, top, read, write)
            local insn = data.insn
            if ((insn.name == "CALL" or insn.name == "CALLFB") and insn.C == 0)
                or (insn.name == "GETVARARGS" and insn.B == 0) then
                top = insn.A
            end
        end
    end

    local function solve()
        liveIn, captured = {}, {}
        local definitions, queue, queued = {}, {}, {}
        for _, block in ipairs(blocks) do
            cooperativeCheckpoint()
            local uses, defs = {}, {}
            walk(block,
                function(register) if not defs[register] then uses[register] = true end end,
                function(register) defs[register] = true end)
            for _, data in ipairs(block.instructions) do
                if data.insn.name == "CAPTURE" and data.insn.A == 1 then captured[data.insn.B or 0] = true end
            end
            liveIn[block], definitions[block] = uses, defs
            queue[#queue + 1] = block
            queued[block] = true
        end
        local steps = 0
        while #queue > 0 do
            local block = table.remove(queue)
            queued[block] = nil
            steps += 1
            if steps % 512 == 0 then cooperativeCheckpoint() end
            local live, defs, changed = liveIn[block], definitions[block], false
            for _, successor in ipairs(block.successors) do
                for register in pairs(liveIn[successor] or {}) do
                    if not defs[register] and not live[register] then
                        live[register] = true
                        changed = true
                    end
                end
            end
            if changed then
                for _, previous in ipairs(block.predecessors) do
                    if not queued[previous] then
                        queued[previous] = true
                        queue[#queue + 1] = previous
                    end
                end
            end
        end
    end

    return function(block)
        if not liveIn then solve() end
        local unread, written = {}, {}
        walk(block,
            function(register) unread[register] = nil end,
            function(register) unread[register] = true written[register] = true end)
        -- A value the block never reads itself would silently disappear.
        if next(unread) ~= nil then return false end
        for register in pairs(written) do
            if captured[register] then return false end
            for _, successor in ipairs(block.successors) do
                if (liveIn[successor] or {})[register] then return false end
            end
        end
        return true
    end
end

local function structureControlFlow(blocks, api, baseLevel, ladders)
    local blockAt, endingAt, latchEnd, firstSource = {}, {}, {}, {}
    local sources = {}
    for _, block in ipairs(blocks) do
        blockAt[block.startPc] = block
        endingAt[block.nextPc] = block
        local target = block.target
        if target then
            if (block.kind == "jump" or block.kind == "cond") and target <= block.term.pc then
                if not latchEnd[target] or block.nextPc > latchEnd[target] then
                    latchEnd[target] = block.nextPc
                end
            end
            if not firstSource[target] or block.term.pc < firstSource[target] then
                firstSource[target] = block.term.pc
            end
            sources[target] = sources[target] or {}
            table_insert(sources[target], block.term.pc)
        end
    end
    local finalPc = blocks[#blocks].nextPc
    local forLatch = {}
    for _, block in ipairs(blocks) do
        if (block.kind == "fornloop" or block.kind == "forgloop") and block.target then
            forLatch[block.target] = block
        end
    end

    -- The compiler retargets jumps that land on an unconditional forward jump.
    local function followJumps(pc)
        local block = blockAt[pc]
        while block and block.kind == "jump" and #block.instructions == 1
            and (block.term.insn.name == "JUMP" or block.term.insn.name == "JUMPX") and block.target > pc do
            pc = block.target
            block = blockAt[pc]
        end
        return pc
    end
    local emitted = {}

    local function fail(reason, pc)
        error({veloxStructure = string_format("%s near word PC %s", reason, tostring(pc)), pc = pc}, 0)
    end

    local function inLadder(pc)
        for startPc, exitPc in pairs(ladders or {}) do
            if pc >= startPc and pc < exitPc then return true end
        end
        return false
    end

    local function take(block)
        if emitted[block] then fail("a block is reachable along two unstructured paths", block.startPc) end
        emitted[block] = true
    end

    -- True when a branch located before `pc` lands inside [pc, stop).
    local function enteredFromEarlier(pc, stop)
        local cursor = pc
        while cursor < stop do
            local block = blockAt[cursor]
            if not block then return false end
            if firstSource[cursor] and firstSource[cursor] < pc then return true end
            cursor = block.nextPc
        end
        return false
    end

    -- True when any branch lands inside [pc, stop).
    local function enteredAnywhere(pc, stop)
        local cursor = pc
        while cursor < stop do
            local block = blockAt[cursor]
            if not block or sources[cursor] then return true end
            cursor = block.nextPc
        end
        return false
    end

    local function copySet(source)
        local result = {}
        for key, value in pairs(source) do result[key] = value end
        return result
    end

    -- Jumps that leave a loop may have been threaded past an unconditional jump at its exit.
    local function loopContext(ctx, header, continuePc, exitPc, stop, follows)
        local breaks = {[exitPc] = true, [followJumps(exitPc)] = true}
        if exitPc == stop then
            for pc in pairs(follows) do breaks[pc] = true end
        end
        local open = copySet(ctx.open)
        if header then open[header] = true end
        return {breaks = breaks, continues = {[continuePc] = true}, open = open}
    end

    local canDrop = newInlineCheck(blocks)

    -- Register values of a block that only evaluates a condition, or nil if it does more
    -- than that, or if a later block still needs one of those registers.
    local function foldable(member)
        if not canDrop(member) then return nil end
        local values = {}
        for position = 1, #member.instructions - 1 do
            local register, expression = api.expression(member.instructions[position], values)
            if not register or not expression then return nil end
            values[register] = expression
        end
        return values
    end

    local function onlySourcedBy(block, members)
        for _, source in ipairs(sources[block.startPc] or {}) do
            local internal = false
            for _, member in ipairs(members) do
                if member.term.pc == source then internal = true break end
            end
            if not internal then return false end
        end
        return true
    end

    local function shortCircuitChain(block, stop, ctx)
        local run = {block}
        local cursor = block
        while #run < 40 do
            local following = blockAt[cursor.nextPc]
            if not following or following.kind ~= "cond" or following.startPc >= stop
                or following.target <= following.term.pc
                or latchEnd[following.startPc] or not onlySourcedBy(following, run)
                or inLadder(following.startPc) then
                break
            end
            run[#run + 1] = following
            cursor = following
        end
        for count = #run, 2, -1 do
            local thenPc, elsePc = run[count].nextPc, run[count].target
            local valid = elsePc ~= thenPc and elsePc > run[count].term.pc
            local reachesThen, internal, pure = false, false, true
            local members = {}
            for index = 1, count do members[index] = run[index] end
            for index = 1, count do
                local member = run[index]
                if valid and member.target ~= elsePc then
                    if member.target == thenPc then
                        reachesThen = true
                    else
                        local inside = false
                        for other = index + 1, count do
                            if run[other].startPc == member.target then inside = true break end
                        end
                        if inside then internal = true else valid = false end
                    end
                end
                if index > 1 and #member.instructions > 1 then pure = false end
            end
            if valid and not pure and not reachesThen and not internal then
                -- Plain nested ifs are clearer unless an else-branch makes nesting impossible.
                local previous = endingAt[elsePc]
                valid = previous ~= nil and previous.kind == "jump" and previous.target > elsePc
                    and not ctx.breaks[previous.target]
            end
            local inlined = {{}}
            if valid then
                for index = 2, count do
                    local values = foldable(run[index])
                    if not values then
                        inlined = nil
                        valid = not internal
                        break
                    end
                    inlined[index] = values
                end
            end
            if valid then
                return members, thenPc, elsePc, inlined
            end
        end
        return nil
    end

    local emit
    local inlinedReturns = {}

    -- A block that is only `return` with fixed values: branching to it equals returning.
    local function isReturnOnly(pc)
        local block = blockAt[pc]
        return block ~= nil and block.kind == "return" and #block.instructions == 1 and (block.term.insn.B or 0) >= 1
    end


    -- Condition blocks directly before a loop's closing jump, each leaving the loop or
    -- falling back to it. The first block may only be folded when something jumps to it,
    -- otherwise it may hold ordinary body statements.
    local function repeatCondition(headerPc, latchPc, exitPc)
        local members, inlined = {}, {}
        local block = endingAt[latchPc]
        while block and block.kind == "cond" and block.startPc > headerPc and #members < 40
            and not inLadder(block.startPc) do
            local valid = block.target == exitPc or block.target == latchPc
            for _, member in ipairs(members) do
                if block.target == member.startPc then valid = true break end
            end
            local values = valid and foldable(block)
            if not values then break end
            table.insert(members, 1, block)
            table.insert(inlined, 1, values)
            block = endingAt[block.startPc]
        end
        local changed = true
        while changed and #members > 0 do
            changed = #members[1].instructions > 1 and not sources[members[1].startPc]
            for index = 2, #members do
                if not onlySourcedBy(members[index], members) then changed = true break end
            end
            if changed then
                table.remove(members, 1)
                table.remove(inlined, 1)
            end
        end
        if #members == 0 then return nil end
        return members, inlined
    end

    local function chainCondition(members, thenPc, elsePc, inlined, level, out)
        local count = #members
        if inlined then
            local reachesThen = composeChain(members, inlined, thenPc, elsePc, api)
            if reachesThen == true or reachesThen == false then
                fail("a condition chain has no effect", members[1].term.pc)
            end
            for index = 2, count do take(members[index]) end
            return negatedPair(render(negate(reachesThen)), render(reachesThen))
        end
        -- One flag per function: it is read right after it is set, and a new local for
        -- every chain would exceed Luau's 200-local limit in large functions.
        api.usedCondition = true
        local flag = api.conditionName
        local pad = string_rep("  ", level)
        out[#out + 1] = pad .. flag .. " = false"
        local function step(index, depth)
            local member = members[index]
            local indentStr = string_rep("  ", depth)
            if index > 1 then
                take(member)
                api.statements(member, out, indentStr)
            end
            local jump, fall = branchCondition(member, api)
            if index == count then
                out[#out + 1] = indentStr .. flag .. " = " .. fall.expr
            elseif member.target == thenPc then
                out[#out + 1] = indentStr .. "if " .. jump.expr .. " then"
                out[#out + 1] = indentStr .. "  " .. flag .. " = true"
                out[#out + 1] = indentStr .. "else"
                step(index + 1, depth + 1)
                out[#out + 1] = indentStr .. "end"
            else
                out[#out + 1] = indentStr .. "if " .. fall.expr .. " then"
                step(index + 1, depth + 1)
                out[#out + 1] = indentStr .. "end"
            end
        end
        step(1, level)
        return negatedPair("not " .. flag, flag)
    end

    -- A forward-only region that does not nest as `if` blocks (typically `a and b or c`
    -- used as a value) runs its blocks in order, each guarded by the step that selects it.
    local function emitLadder(startPc, exitPc, level, out)
        local pad = string_rep("  ", level)
        local inner, body = pad .. "  ", pad .. "    "
        out[#out + 1] = pad .. "do -- VELOX_NOTE: evaluated step by step to keep the original branch order"
        out[#out + 1] = inner .. "local __velox_step = " .. tostring(startPc)
        local pc = startPc
        while pc < exitPc do
            cooperativeCheckpoint()
            local block = blockAt[pc]
            if not block then fail("a branch enters the middle of a block", pc) end
            take(block)
            local guarded = pc ~= startPc
            local indentStr = guarded and body or inner
            if guarded then out[#out + 1] = inner .. "if __velox_step == " .. tostring(pc) .. " then" end
            api.statements(block, out, indentStr)
            if block.kind == "cond" then
                local jump = branchCondition(block, api)
                out[#out + 1] = indentStr .. "if " .. jump.expr .. " then __velox_step = " .. tostring(block.target)
                    .. " else __velox_step = " .. tostring(block.nextPc) .. " end"
            elseif block.kind == "jump" then
                out[#out + 1] = indentStr .. "__velox_step = " .. tostring(block.target)
            elseif block.kind == "fall" then
                out[#out + 1] = indentStr .. "__velox_step = " .. tostring(block.nextPc)
            elseif block.kind ~= "return" then
                fail("a step-by-step region contains a loop", pc)
            end
            if guarded then out[#out + 1] = inner .. "end" end
            pc = block.nextPc
        end
        out[#out + 1] = pad .. "end"
    end

    -- An else-branch that is itself a single if-statement is folded into `elseif`.
    local function asElseIf(lines, level)
        local inner = string_rep("  ", level + 1)
        if #lines < 2 or lines[#lines] ~= inner .. "end" or lines[1]:sub(1, #inner + 3) ~= inner .. "if " then
            return nil
        end
        for index = 2, #lines - 1 do
            local line = lines[index]
            if line:sub(1, #inner) ~= inner then return nil end
            if line:sub(#inner + 1, #inner + 1) ~= " "
                and line:sub(#inner + 1) ~= "else" and line:sub(#inner + 1, #inner + 7) ~= "elseif " then
                return nil
            end
        end
        local folded = {string_rep("  ", level) .. "elseif " .. lines[1]:sub(#inner + 4)}
        for index = 2, #lines - 1 do folded[#folded + 1] = lines[index]:sub(3) end
        return folded
    end

    local function appendAll(out, lines)
        for _, line in ipairs(lines) do out[#out + 1] = line end
    end

    emit = function(pc, stop, ctx, follows, forbidden, level, out, guards)
        if level - baseLevel > MAX_STRUCTURE_DEPTH then fail("control flow is nested too deeply", pc) end
        local pad = string_rep("  ", level)

        local function fallTo(nextPc)
            if nextPc >= stop and ctx.breaks[nextPc] then
                out[#out + 1] = pad .. "break"
            end
            return nextPc
        end

        -- Called after a statement that never falls through (return, break, continue).
        local function abandon(nextPc)
            if nextPc < stop and enteredFromEarlier(nextPc, stop) then
                fail("code after a jump is shared between branches", nextPc)
            end
            return stop
        end

        while pc < stop do
            cooperativeCheckpoint()
            if latchEnd[pc] and not ctx.open[pc] then
                local exitPc = latchEnd[pc]
                if exitPc > stop then fail("a loop crosses a branch boundary", pc) end
                local inner = loopContext(ctx, pc, pc, exitPc, stop, follows)
                local latch = endingAt[exitPc]
                -- `continue` in a while-loop jumps forward to the closing JUMPBACK
                inner.continues[latch.term.pc] = true
                local members, inlined = nil, nil
                if latch.startPc == latch.term.pc and not sources[latch.startPc]
                    and sources[pc] and #sources[pc] == 1 then
                    members, inlined = repeatCondition(pc, latch.startPc, exitPc)
                end
                if members then
                    -- body, test, jump back: a repeat ... until loop
                    local condPc = members[1].startPc
                    inner.continues = {[condPc] = true}
                    local body = {}
                    emit(pc, condPc, inner, {[condPc] = true}, nil, level + 1, body)
                    local exits = composeChain(members, inlined, exitPc, latch.startPc, api)
                    if exits == true or exits == false then fail("a loop condition has no effect", condPc) end
                    for _, member in ipairs(members) do take(member) end
                    take(latch)
                    out[#out + 1] = pad .. "repeat"
                    appendAll(out, body)
                    out[#out + 1] = pad .. "until " .. render(exits)
                else
                    local body, bodyGuards = {}, {}
                    emit(pc, exitPc, inner, {}, nil, level + 1, body, bodyGuards)
                    while body[#body] == pad .. "  continue" do body[#body] = nil end
                    local condition = bodyGuards[1]
                    if condition then
                        out[#out + 1] = pad .. "while " .. condition .. " do"
                        table.remove(body, 1)
                    else
                        out[#out + 1] = pad .. "while true do"
                    end
                    appendAll(out, body)
                    out[#out + 1] = pad .. "end"
                end
                pc = fallTo(exitPc)
                continue
            end

            local ladderEnd = ladders and ladders[pc]
            if ladderEnd then
                if ladderEnd > stop then fail("a step-by-step region crosses a branch boundary", pc) end
                emitLadder(pc, ladderEnd, level, out)
                pc = fallTo(ladderEnd)
                continue
            end

            local block = blockAt[pc]
            if not block then fail("a branch enters the middle of a block", pc) end
            take(block)
            api.statements(block, out, pad)
            local term, kind, target, nextPc = block.term, block.kind, block.target, block.nextPc

            if term.pc >= stop then
                if kind ~= "fornloop" and kind ~= "forgloop" then fail("unexpected region boundary", term.pc) end
                pc = stop
            elseif kind == "fall" then
                pc = fallTo(nextPc)
            elseif kind == "return" then
                pc = abandon(nextPc)
            elseif kind == "jump" then
                if target == nextPc then
                    pc = fallTo(nextPc)
                elseif ctx.breaks[target] then
                    out[#out + 1] = pad .. "break"
                    pc = abandon(nextPc)
                elseif follows[target] and nextPc >= stop then
                    pc = stop
                elseif ctx.continues[target] then
                    out[#out + 1] = pad .. "continue"
                    pc = abandon(nextPc)
                elseif follows[target] then
                    pc = abandon(nextPc)
                elseif target > nextPc and target <= stop and not enteredAnywhere(nextPc, target) then
                    pc = fallTo(target)
                else
                    fail("an unstructured jump was found", term.pc)
                end
            elseif kind == "cond" then
                local members, thenPc, elsePc, inlined = shortCircuitChain(block, stop, ctx)
                local jump, fall
                if members then
                    jump, fall = chainCondition(members, thenPc, elsePc, inlined, level, out)
                    target, nextPc, term = elsePc, thenPc, members[#members].term
                else
                    jump, fall = branchCondition(block, api)
                end

                if target <= term.pc then
                    if not ctx.continues[target] then fail("an unstructured backward branch was found", term.pc) end
                    if nextPc >= stop and ctx.breaks[nextPc] then
                        out[#out + 1] = pad .. "if " .. fall.expr .. " then break end"
                        pc = stop
                    else
                        out[#out + 1] = pad .. "if " .. jump.expr .. " then continue end"
                        pc = fallTo(nextPc)
                    end
                elseif ctx.breaks[target] then
                    out[#out + 1] = pad .. "if " .. jump.expr .. " then break end"
                    if guards and #out == 1 then guards[1] = fall.expr end
                    pc = fallTo(nextPc)
                elseif ctx.continues[target] and target > stop then
                    out[#out + 1] = pad .. "if " .. jump.expr .. " then continue end"
                    pc = fallTo(nextPc)
                elseif target == nextPc then
                    pc = fallTo(nextPc)
                elseif target <= stop then
                    if target == forbidden then fail("a condition jumps into an else-branch", term.pc) end
                    local previous = endingAt[target]
                    local merge = nil
                    if previous and previous.kind == "jump" and previous.term.pc >= nextPc
                        and previous.target > target and not ctx.breaks[previous.target]
                        and (previous.target <= stop or follows[previous.target]) then
                        merge = previous.target
                        -- A `break`/`continue` closing the then-branch is not an else separator
                        -- when a branch inside it also lands on the following code.
                        if ctx.continues[merge] then
                            for _, source in ipairs(sources[target]) do
                                if source >= nextPc and source < previous.term.pc then
                                    merge = nil
                                    break
                                end
                            end
                        end
                    end
                    local thenLines, elseLines = {}, {}
                    if merge then
                        local thenFollows, elseFollows = {[merge] = true}, {[merge] = true}
                        if merge >= stop then
                            for key in pairs(follows) do thenFollows[key] = true elseFollows[key] = true end
                        end
                        local elseStop = math_min(merge, stop)
                        emit(nextPc, target, ctx, thenFollows, target, level + 1, thenLines)
                        emit(target, elseStop, ctx, elseFollows, forbidden, level + 1, elseLines)
                        pc = elseStop
                    else
                        local thenFollows = {[target] = true}
                        if target == stop then
                            for key in pairs(follows) do thenFollows[key] = true end
                        end
                        emit(nextPc, target, ctx, thenFollows, forbidden, level + 1, thenLines)
                        pc = target
                    end
                    if #thenLines == 0 and #elseLines > 0 then
                        out[#out + 1] = pad .. "if " .. jump.expr .. " then"
                        appendAll(out, elseLines)
                    else
                        out[#out + 1] = pad .. "if " .. fall.expr .. " then"
                        appendAll(out, thenLines)
                        if #elseLines > 0 then
                            local folded = asElseIf(elseLines, level)
                            if folded then
                                appendAll(out, folded)
                            else
                                out[#out + 1] = pad .. "else"
                                appendAll(out, elseLines)
                            end
                        end
                    end
                    out[#out + 1] = pad .. "end"
                    pc = fallTo(pc)
                elseif follows[target] then
                    local body = {}
                    emit(nextPc, stop, ctx, follows, forbidden, level + 1, body)
                    out[#out + 1] = pad .. "if " .. fall.expr .. " then"
                    appendAll(out, body)
                    out[#out + 1] = pad .. "end"
                    pc = stop
                elseif isReturnOnly(target) then
                    inlinedReturns[blockAt[target]] = true
                    out[#out + 1] = pad .. "if " .. jump.expr .. " then"
                    api.statements(blockAt[target], out, pad .. "  ")
                    out[#out + 1] = pad .. "end"
                    pc = fallTo(nextPc)
                else
                    fail("a condition leaves its enclosing block", term.pc)
                end
            elseif kind == "fornprep" then
                local latch = forLatch[nextPc]
                if not latch or latch.kind ~= "fornloop" or latch.nextPc > stop
                    or (target ~= latch.nextPc and target ~= followJumps(latch.nextPc)) then
                    fail("a numeric for-loop is malformed", term.pc)
                end
                local exitPc = latch.nextPc
                local base = term.insn.A or 0
                local variable = api.reg(base + 2, term)
                local inner = loopContext(ctx, nil, latch.term.pc, exitPc, stop, follows)
                local body = {}
                emit(nextPc, latch.term.pc, inner, {[latch.term.pc] = true}, nil, level + 1, body)
                if not emitted[latch] then take(latch) end
                out[#out + 1] = pad .. "for " .. variable .. " = " .. variable .. ", "
                    .. api.reg(base, term) .. ", " .. api.reg(base + 1, term) .. " do"
                appendAll(out, body)
                out[#out + 1] = pad .. "end"
                pc = fallTo(exitPc)
            elseif kind == "forgprep" then
                local latch = blockAt[target]
                if not latch or latch.term.pc ~= target then
                    latch = nil
                    for _, candidate in ipairs(blocks) do
                        if candidate.term.pc == target then latch = candidate break end
                    end
                end
                if not latch or latch.kind ~= "forgloop" or latch.target ~= nextPc or latch.nextPc > stop then
                    fail("a generic for-loop is malformed", term.pc)
                end
                local base = term.insn.A or 0
                local count = bit_band(latch.term.aux or 0, 0xFF)
                if count < 1 or count > 32 then fail("a generic for-loop has an invalid variable count", target) end
                local variables = {}
                for index = 1, count do variables[index] = api.reg(base + 2 + index, term) end
                local exitPc = latch.nextPc
                local inner = loopContext(ctx, nil, target, exitPc, stop, follows)
                local body = {}
                emit(nextPc, target, inner, {[target] = true}, nil, level + 1, body)
                if not emitted[latch] then take(latch) end
                out[#out + 1] = pad .. "for " .. table_concat(variables, ", ") .. " in "
                    .. api.reg(base, term) .. ", " .. api.reg(base + 1, term) .. ", " .. api.reg(base + 2, term) .. " do"
                appendAll(out, body)
                out[#out + 1] = pad .. "end"
                pc = fallTo(exitPc)
            else
                fail("a loop instruction appears outside its loop", term.pc)
            end
        end
    end

    local lines = {}
    emit(0, finalPc, {breaks = {}, continues = {}, open = {}}, {}, nil, baseLevel, lines)

    -- An inlined return needs no sequential copy unless some block falls straight into it.
    for index = 2, #blocks do
        local previous = blocks[index - 1].kind
        if previous ~= "jump" and previous ~= "return" and previous ~= "forgprep" then
            inlinedReturns[blocks[index]] = nil
        end
    end

    local reachable, queue = {[blocks[1]] = true}, {blocks[1]}
    local cursor = 1
    while queue[cursor] do
        local current = queue[cursor]
        cursor += 1
        if not emitted[current] and not inlinedReturns[current] then
            fail("reachable code could not be placed", current.startPc)
        end
        for _, successor in ipairs(current.successors) do
            if not reachable[successor] then
                reachable[successor] = true
                queue[#queue + 1] = successor
            end
        end
    end
    return lines
end

-- Smallest closed forward-only region around `failurePc`: entered only at its first block,
-- left only at its end. Returns nil when the failure involves a loop or has no such region.
local function findLadderRegion(blocks, failurePc, ladders)
    local position = nil
    for index, block in ipairs(blocks) do
        if failurePc >= block.startPc and failurePc < block.nextPc then position = index break end
    end
    if not position then return nil end
    local straight = {fall = true, cond = true, jump = true, ["return"] = true}
    for first = position, math.max(1, position - 300), -1 do
        cooperativeCheckpoint()
        local head = blocks[first]
        local startPc, exitPc = head.startPc, blocks[position].nextPc
        local usable = head.kind == "cond"
        for otherStart, otherExit in pairs(ladders) do
            if otherStart < startPc and startPc < otherExit then usable = false end
        end
        local index = first
        while usable and blocks[index] and blocks[index].startPc < exitPc do
            local block = blocks[index]
            exitPc = math.max(exitPc, ladders[block.startPc] or exitPc)
            if not straight[block.kind] then
                usable = false
            elseif block.target then
                if block.target <= block.term.pc then
                    usable = false
                else
                    exitPc = math.max(exitPc, block.target)
                end
            end
            index += 1
        end
        if usable then
            for _, block in ipairs(blocks) do
                local target = block.target
                if target and target > startPc and target < exitPc
                    and (block.startPc < startPc or block.startPc >= exitPc) then
                    usable = false
                    break
                end
            end
        end
        if usable and ladders[startPc] ~= exitPc then
            return startPc, exitPc
        end
    end
    return nil
end

-- Dry-runs the structurer, adding step-by-step regions until the whole function fits.
local function planStructure(blocks, api, level)
    local ladders, failure = {}, nil
    for _ = 1, 100 do
        local ok, problem = pcall(structureControlFlow, blocks, api, level, ladders)
        if ok then return true, nil, ladders end
        if not (type(problem) == "table" and problem.veloxStructure) then
            error(problem, 0)
        end
        failure = failure or problem
        local startPc, exitPc = nil, nil
        if type(problem.pc) == "number" then
            startPc, exitPc = findLadderRegion(blocks, problem.pc, ladders)
        end
        if not startPc then break end
        for otherStart in pairs(ladders) do
            if otherStart >= startPc and otherStart < exitPc then ladders[otherStart] = nil end
        end
        ladders[startPc] = exitPc
    end
    return false, failure, nil
end

-- Exact rendering for recovery: each block is one state of a loop, so no control flow is guessed.
local function emitStateLoop(blocks, api, level)
    local pad = string_rep("  ", level)
    local inner, body = pad .. "  ", pad .. "    "
    local state = api.stateName
    local known = {}
    for _, block in ipairs(blocks) do known[block.startPc] = true end
    local function target(pc)
        if not known[pc] then
            error({veloxStructure = "a jump leaves the function near word PC " .. tostring(pc)}, 0)
        end
        return state .. " = " .. tostring(pc)
    end

    local lines = {
        pad .. "-- VELOX_NOTE: control flow is shown as a state loop; behaviour is preserved, source layout is not.",
        pad .. "local " .. state .. " = " .. tostring(blocks[1].startPc),
        pad .. "while true do",
    }
    local function add(text) lines[#lines + 1] = body .. text end
    local function choose(condition, whenTrue, whenFalse)
        add("if " .. condition .. " then " .. target(whenTrue) .. " else " .. target(whenFalse) .. " end")
    end
    local function forCondition(base, term)
        local limit, step, index = api.reg(base, term), api.reg(base + 1, term), api.reg(base + 2, term)
        return "(" .. step .. " > 0 and " .. index .. " <= " .. limit .. ") or ("
            .. step .. " <= 0 and " .. limit .. " <= " .. index .. ")", step, index
    end

    for _, block in ipairs(blocks) do
        cooperativeCheckpoint()
        lines[#lines + 1] = inner .. "if " .. state .. " == " .. tostring(block.startPc) .. " then"
        api.statements(block, lines, body)
        local term, kind = block.term, block.kind
        local base = term.insn.A or 0
        if kind == "cond" then
            choose(branchCondition(block, api).expr, block.target, block.nextPc)
        elseif kind == "jump" then
            add(target(block.target))
        elseif kind == "fall" then
            add(target(block.nextPc))
        elseif kind == "fornprep" then
            choose(forCondition(base, term), block.nextPc, block.target)
        elseif kind == "fornloop" then
            local condition, step, index = forCondition(base, term)
            add(index .. " = " .. index .. " + " .. step)
            choose(condition, block.target, block.nextPc)
        elseif kind == "forgprep" then
            local generator, object, control = api.reg(base, term), api.reg(base + 1, term), api.reg(base + 2, term)
            local triple = generator .. ", " .. object .. ", " .. control
            add("if type(" .. generator .. ") ~= \"function\" then")
            add("  local __velox_meta = getmetatable(" .. generator .. ")")
            add("  if type(__velox_meta) == \"table\" and __velox_meta.__iter then")
            add("    " .. triple .. " = __velox_meta.__iter(" .. generator .. ")")
            add("  elseif type(" .. generator .. ") == \"table\" and not (type(__velox_meta) == \"table\" and __velox_meta.__call) then")
            add("    " .. triple .. " = next, " .. generator .. ", nil")
            add("  end")
            add("end")
            add(target(block.target))
        elseif kind == "forgloop" then
            local count = bit_band(term.aux or 0, 0xFF)
            if count < 1 or count > 32 then
                error({veloxStructure = "a generic for-loop has an invalid variable count"}, 0)
            end
            local variables = {}
            for index = 1, count do variables[index] = api.reg(base + 2 + index, term) end
            local control = api.reg(base + 2, term)
            add(table_concat(variables, ", ") .. " = " .. api.reg(base, term) .. "("
                .. api.reg(base + 1, term) .. ", " .. control .. ")")
            add("if " .. variables[1] .. " ~= nil then " .. control .. " = " .. variables[1] .. " "
                .. target(block.target) .. " else " .. target(block.nextPc) .. " end")
        elseif kind ~= "return" then
            error({veloxStructure = "an unknown block type was found"}, 0)
        end
        lines[#lines + 1] = inner .. "end"
    end
    lines[#lines + 1] = pad .. "end"
    return lines
end

-- Used when structure cannot be proven: every block is kept, in bytecode order.
local function listBlocksInOrder(blocks, api, level)
    local lines = {}
    local pad = string_rep("  ", level)
    for _, block in ipairs(blocks) do
        cooperativeCheckpoint()
        lines[#lines + 1] = pad .. "-- block at word PC " .. tostring(block.startPc)
        lines[#lines + 1] = pad .. "do"
        api.statements(block, lines, pad .. "  ")
        lines[#lines + 1] = pad .. "end"
        if block.kind == "cond" then
            local jump = branchCondition(block, api)
            lines[#lines + 1] = pad .. "-- if " .. jump.expr:gsub("[\r\n]", " ") .. " then jump to word PC " .. tostring(block.target)
        elseif block.target then
            lines[#lines + 1] = pad .. "-- " .. tostring(block.term.insn.name) .. ": jump to word PC " .. tostring(block.target)
        end
    end
    return lines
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

			block.term = lastData
			block.nextPc = nextPc
			block.kind = CONTROL_KINDS[name] or "fall"
			if name == "LOADB" and (lastData.insn.C or 0) ~= 0 then
				block.kind = "jump"
			end
			if block.kind == "jump" or block.kind == "cond" or block.kind == "fornprep"
				or block.kind == "fornloop" or block.kind == "forgprep" or block.kind == "forgloop" then
				block.target = target
			end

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
local generateCode
local disassemble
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

local function reservedNames(upvalueMapping)
    local reserved = {}
    for _, name in pairs(upvalueMapping or {}) do
        reserved[name] = true
    end
    return reserved
end

local function getStableParameterNames(childProto, reserved)
    local params = {}
    local used = {}
    local paramCount = tonumber(childProto and childProto.parameterCount) or 0
    for i = 0, paramCount - 1 do

        local baseName = getUniqueDebugNameForRegister(childProto, i, true) or ("p" .. tostring(i + 1))
        local name = baseName
        local suffix = 1
        while used[name] or (reserved and reserved[name]) do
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

-- Root names of every global or import read or written anywhere in the chunk.
local function globalNames(decoded)
    if decoded.globalNames then return decoded.globalNames end
    local names = {}
    for _, proto in ipairs(decoded.protos or {}) do
        for _, data in ipairs(proto.instructions or {}) do
            local name, index = data.insn and data.insn.name, nil
            if name == "GETGLOBAL" or name == "SETGLOBAL" then
                index = data.aux
            elseif name == "GETIMPORT" and data.aux then
                index = bit_band(bit_rshift(data.aux, 20), 0x3FF)
            end
            local text = index and resolveConstString(proto.constants, index)
            if text then names[text] = true end
        end
    end
    decoded.globalNames = names
    return names
end

local function buildParamList(childProto, decoded, upvalueMapping)
    local reserved = reservedNames(upvalueMapping)
    for name in pairs(globalNames(decoded)) do
        reserved[name] = true
    end
    local params = getStableParameterNames(childProto, reserved)
    if childProto and childProto.isVararg then
        params[#params + 1] = "..."
    end
    return table_concat(params, ", ")
end
local decompileProtoBody
-- Instructions that may sit between a variable-length result and the call that consumes it.
local MULTRET_PASSTHROUGH = {
    FASTCALL = true, FASTCALL1 = true, FASTCALL2 = true, FASTCALL2K = true, FASTCALL3 = true,
    FASTPCALL = true, GETIMPORT = true, GETGLOBAL = true, GETTABLEKS = true, MOVE = true,
    COVERAGE = true, NOP = true,
}

local function consumesMultret(insn)
    local name = insn.name
    return ((name == "CALL" or name == "CALLFB" or name == "RETURN") and insn.B == 0)
        or (name == "SETLIST" and insn.C == 0)
end

local function structureFunction(blocks, indent, trackedValues, strings, proto, regNames, decoded, upvalueMapping)
    cooperativeCheckpoint()
    local pendingSelfCalls = {}
    local regValues = {}
    local regContents = {}
    local registerCount = tonumber(proto and proto._veloxRegisterCount) or 0
    for registerIndex = 0, registerCount - 1 do
        regValues[registerIndex] = true
        local stableName = regNames[registerIndex] or ("r" .. tostring(registerIndex))
        regNames[registerIndex] = stableName
        regValues[stableName] = true
    end
    local maxStackSize = tonumber(proto and proto.maxStackSize)

    local function addWarning(message)
        proto.cfgWarnings = proto.cfgWarnings or {}
        for _, existing in ipairs(proto.cfgWarnings) do
            if existing == message then return end
        end
        table_insert(proto.cfgWarnings, message)
    end

    local function getReg(r)
        if type(r) ~= "number" or r < 0 or r > 254 or r % 1 ~= 0
            or (maxStackSize ~= nil and r >= maxStackSize) then
            if not proto._invalidRegisterWarning then
                addWarning(string_format("Invalid register operand passed to source reconstruction: %s (max stack size: %s)", tostring(r), tostring(maxStackSize or "unknown")))
                proto._invalidRegisterWarning = true
            end
            return "__VELOX_INVALID_REGISTER"
        end
        local stableName = regNames[r] or ("r" .. tostring(r))
        regNames[r] = stableName
        regValues[r] = true
        regValues[stableName] = true
        return stableName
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

    -- Value captures become block locals. Very large functions scope each one so the
    -- output stays below the compiler's local limit.
    local valueCaptureTotal = 0
    for _, block in ipairs(blocks) do
        for _, insnData in ipairs(block.instructions) do
            if insnData.insn.name == "CAPTURE" and (insnData.insn.A or 0) == 0 then
                valueCaptureTotal += 1
            end
        end
    end
    local scopeCaptures = registerCount + valueCaptureTotal > 180

    local function newAlias(insn, captureCount)
        local aliasBase = string_format("__velox_capture_p%s_pc%s_%d",
            tostring(proto and proto.index or 0), tostring(insn.pc or insn.A or 0), captureCount)
        local aliasName = aliasBase
        local suffix = 1
        while regNames._usedNames[aliasName] do
            suffix += 1
            aliasName = aliasBase .. "_" .. tostring(suffix)
        end
        regNames._usedNames[aliasName] = true
        return aliasName
    end

    local function emitClosure(block, idx, insnData, lines, pad, skipNext)
        local insn = insnData.insn
        local A = insn.A or 0
        local D = insn.D or 0
        local childId
        if insn.name == "NEWCLOSURE" then
            childId = proto.children and proto.children[D + 1]
        else
            local constEntry = proto.constants and proto.constants[D + 1]
            if constEntry and constEntry.type == "closure" then
                childId = constEntry.value
            end
        end
        local childProto = childId ~= nil and decoded and decoded.protos and decoded.protos[childId + 1] or nil

        local captures, labels, declarations = {}, {}, {}
        local selfAlias, unknownCapture = nil, false
        local nextIdx = idx + 1
        while nextIdx <= #block.instructions and #captures < 255 do
            local captureData = block.instructions[nextIdx]
            local captureInsn = captureData and captureData.insn
            if not captureInsn or captureInsn.name ~= "CAPTURE" then
                break
            end
            local captureType = captureInsn.A or 0
            local sourceIndex = captureInsn.B or 0
            local kind, name
            if captureType == 0 then
                kind = "VAL"
                name = newAlias(insn, #captures)
                if sourceIndex == A then
                    -- a function capturing itself: bind the alias after the assignment
                    selfAlias = selfAlias or {}
                    selfAlias[#selfAlias + 1] = name
                else
                    declarations[#declarations + 1] = "local " .. name .. " = " .. getReg(sourceIndex)
                end
            elseif captureType == 1 then
                kind = "REF"
                name = getReg(sourceIndex)
            elseif captureType == 2 then
                kind = "UPVAL"
                name = getUpvalName(sourceIndex)
            else
                unknownCapture = true
                kind, name = "UNKNOWN", "_capture" .. tostring(#captures)
            end
            captures[#captures + 1] = name
            labels[#labels + 1] = kind .. "(" .. tostring(name) .. ")"
            skipNext[nextIdx] = true
            nextIdx += 1
        end

        local childMapping, diagnostic = {}, nil
        if childProto then
            local childUpvalues = childProto.upvalues or {}
            local expected = tonumber(childProto.upvalueCount) or #childUpvalues
            for upvalueIndex = 0, expected - 1 do
                local debugUpvalue = childUpvalues[upvalueIndex + 1]
                childMapping[upvalueIndex] = captures[upvalueIndex + 1]
                    or (debugUpvalue and debugUpvalue.name)
                    or ("_upval" .. tostring(upvalueIndex))
            end
            if #captures ~= expected then
                diagnostic = string_format("-- VELOX_UNVERIFIED_CAPTURE_MAP: child expects %d upvalues; %d CAPTURE instructions were recovered.", expected, #captures)
            elseif unknownCapture then
                diagnostic = "-- VELOX_UNVERIFIED_CAPTURE_MAP: an unsupported CAPTURE type was encountered."
            end
        end

        local target = nil
        local directAssign = insnData.directTableAssign
        if directAssign then
            local base = getReg(directAssign.tableReg)
            local field = resolveConstString(proto and proto.constants, directAssign.field)
            if field and isValidIdentifier(field) then
                target = base .. "." .. field
            else
                target = base .. "[" .. (field and quoteString(field) or UNRESOLVED_CONSTANT) .. "]"
            end
        end
        local declPrefix = ""
        if not target then
            declPrefix = regValues[A] and "" or "local "
            regValues[A] = true
            regContents[A] = nil
            target = getReg(A)
        end

        local scoped = scopeCaptures and #declarations > 0 and declPrefix == ""
        local inner = pad
        if scoped then
            lines[#lines + 1] = pad .. "do"
            inner = pad .. "  "
        end
        for _, declaration in ipairs(declarations) do
            lines[#lines + 1] = inner .. declaration
        end
        for _, alias in ipairs(selfAlias or {}) do
            lines[#lines + 1] = inner .. "local " .. alias
        end
        if diagnostic then
            lines[#lines + 1] = inner .. diagnostic
        end
        local comment = #labels > 0 and (" --[[ captures: " .. table_concat(labels, ", ") .. " ]] ") or ""
        if childProto then
            lines[#lines + 1] = inner .. declPrefix .. target .. " = function(" .. buildParamList(childProto, decoded, childMapping) .. ")" .. comment
            local body = decompileProtoBody(childProto, decoded, math.floor(#inner / 2) + 1, childMapping)
            if body ~= "" then
                lines[#lines + 1] = body
            end
        else
            lines[#lines + 1] = inner .. "-- VELOX_MISSING_CHILD_PROTO: " .. insn.name .. " operand " .. tostring(D) .. " could not be resolved."
            lines[#lines + 1] = inner .. declPrefix .. target .. " = function()"
            lines[#lines + 1] = inner .. "  -- child function body unavailable"
        end
        lines[#lines + 1] = inner .. "end"
        for _, alias in ipairs(selfAlias or {}) do
            lines[#lines + 1] = inner .. alias .. " = " .. target
        end
        if scoped then
            lines[#lines + 1] = pad .. "end"
        end
    end

    local function flushMultret(lines, pad)
        local multret = pendingSelfCalls.multret
        if not multret then return end
        pendingSelfCalls.multret = nil
        if multret.expr ~= "..." then
            lines[#lines + 1] = pad .. multret.expr
        end
        addWarning("A variable-length result was not consumed where expected.")
    end

    local function statements(block, lines, pad)
        local skipNext = {}
        for idx, insnData in ipairs(block.instructions) do
            if idx % 128 == 0 then cooperativeCheckpoint() end
            if skipNext[idx] then
                continue
            end
            local insn = insnData.insn
            local n = insn.name
            if insnData == block.term and block.kind ~= "return" and block.kind ~= "fall" and n ~= "LOADB" then
                continue
            end
            local multret = pendingSelfCalls.multret
            if multret and not consumesMultret(insn)
                and not (MULTRET_PASSTHROUGH[n] and (insn.A == nil or n:sub(1, 4) == "FAST" or insn.A < multret.reg)) then
                flushMultret(lines, pad)
            end
            if n == "NEWCLOSURE" or n == "DUPCLOSURE" then
                emitClosure(block, idx, insnData, lines, pad, skipNext)
            elseif n == "CLOSEUPVALS" then
                local following = block.instructions[idx + 1]
                if not (following and following.insn.name == "RETURN") then
                    addWarning("A captured local leaves scope here; closures may share one variable in this reconstruction.")
                end
            else
                local code = generateCode(insn, insnData, strings, regValues, trackedValues, proto, regNames, regContents, upvalueMapping, block, pendingSelfCalls)
                if code then
                    lines[#lines + 1] = pad .. code
                end
            end
        end
    end

    -- Side-effect-free value of one instruction, used to fold a loop condition into `until`.
    local function expression(insnData, inlined)
        local insn = insnData.insn
        local name = insn.name
        local A, B, C = insn.A or 0, insn.B or 0, insn.C or 0
        local function operand(register)
            return inlined[register] or getReg(register)
        end
        if name == "LOADN" then
            return A, numberLiteral(insn.D or 0)
        elseif name == "LOADK" then
            return A, constantLiteral(proto.constants and proto.constants[(insn.D or -1) + 1])
        elseif name == "LOADNIL" then
            return A, "nil"
        elseif name == "LOADB" and C == 0 then
            return A, B ~= 0 and "true" or "false"
        elseif name == "MOVE" then
            return A, operand(B)
        elseif name == "LENGTH" then
            return A, "#" .. operand(B)
        elseif name == "GETUPVAL" then
            return A, getUpvalName(B)
        elseif name == "GETTABLEN" then
            return A, operand(B) .. "[" .. tostring(C + 1) .. "]"
        elseif name == "GETTABLE" then
            return A, operand(B) .. "[" .. operand(C) .. "]"
        elseif name == "GETTABLEKS" then
            local field = resolveConstString(proto.constants, insnData.aux)
            if field then
                return A, formatFieldAccess(operand(B), field)
            end
        elseif name == "GETGLOBAL" or name == "GETIMPORT" then
            local code = generateCode(insn, insnData, strings, regValues, trackedValues, proto, regNames, regContents, upvalueMapping, nil, pendingSelfCalls)
            local value = code and code:match("^[%w_]+ = (.+)$")
            if value then
                return A, value
            end
        end
        return nil
    end

    local api = {
        expression = expression,
        reg = function(r) return getReg(r) end,
        constant = function(index)
            return constantLiteral(proto.constants and proto.constants[index + 1]) or UNRESOLVED_CONSTANT
        end,
        statements = function() end,
    }

    for _, block in ipairs(blocks) do
        if not block.term then
            error("control-flow metadata is missing for a block")
        end
    end

    api.conditionName = "__velox_cond"
    while regNames._usedNames[api.conditionName] do api.conditionName = api.conditionName .. "_" end

    -- A dry run proves the layout can be structured before any instruction is emitted.
    local structured, failure, ladders = planStructure(blocks, api, indent)
    api.statements = statements
    local lines
    if structured then
        api.usedCondition = false
        lines = structureControlFlow(blocks, api, indent, ladders)
        if api.usedCondition then
            table_insert(lines, 1, string_rep("  ", indent) .. "local " .. api.conditionName)
        end
    else
        -- The state loop keeps behaviour; the plain block listing is only a last resort.
        local stateName = "__velox_state"
        while regNames._usedNames[stateName] do stateName = stateName .. "_" end
        api.stateName = stateName
        local stateOk, stateLines = pcall(emitStateLoop, blocks, api, indent)
        if stateOk then
            lines = stateLines
            if not decoded.recoveryEmission then
                addWarning("Control flow could not be structured (" .. failure.veloxStructure
                    .. "); it is shown as a state loop instead of the original layout.")
            end
        else
            pendingSelfCalls = {}
            addWarning("Control flow could not be structured (" .. failure.veloxStructure
                .. "); blocks are listed in bytecode order and are NOT equivalent to the original.")
            lines = listBlocksInOrder(blocks, api, indent)
        end
    end
    flushMultret(lines, string_rep("  ", indent))

    local finalReturn = string_rep("  ", indent) .. "return "
    if #lines > 1 and lines[#lines] == finalReturn then
        lines[#lines] = nil
    end
    return table_concat(lines, "\n")
end
decompileProtoBody = function(proto, decoded, indent, upvalueMapping)
    if not proto then
        return "-- proto is nil"
    end
    if indent > 100 then
        return "-- VELOX_DIAGNOSTIC: function nesting limit reached; inner function omitted"
    end
    decoded.expansions = (decoded.expansions or 0) + 1
    if decoded.expansions > math.max(4096, 8 * #(decoded.protos or {})) then
        return "-- VELOX_DIAGNOSTIC: function expansion limit reached; inner function omitted"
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
    cooperativeCheckpoint()
    local regValues = {}
    local regNames = {}
    regNames._usedNames = {}
    local reserved = reservedNames(upvalueMapping)
    for name in pairs(globalNames(decoded)) do
        reserved[name] = true
    end
    for name in pairs(reserved) do
        regNames._usedNames[name] = true
    end
    local registerCount = getRegisterCount(proto, blocks)
    proto._veloxRegisterCount = registerCount
    local parameterNames = getStableParameterNames(proto, reserved)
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
    if not blocks[1] then
        return "-- blocks[1] is nil"
    end
    local ok3, result = pcall(structureFunction, blocks, indent, {}, decoded.strings,
        proto, regNames, decoded, upvalueMapping)
    if not ok3 then
        return "-- Failed to structure block: " .. tostring(result)
    end
    if not result then
        return "-- structureBlock returned nil"
    end
    local declarations = {}
    if result == "" then
        -- Keep going so that the reason (parser or CFG diagnostics) is shown with it.
        result = "-- structureBlock returned empty string"
    else
        for registerIndex = tonumber(proto.parameterCount) or 0, registerCount - 1 do
            declarations[#declarations + 1] = regNames[registerIndex]
        end
    end
    -- Luau allows 200 locals per function; very large frames declare only the names in use.
    if #declarations > 180 then
        local used = {}
        for word in result:gmatch("[%a_][%w_]*") do used[word] = true end
        local needed = {}
        for _, name in ipairs(declarations) do
            if used[name] then needed[#needed + 1] = name end
        end
        declarations = needed
    end
    if #declarations > 0 then
        result = string_rep("  ", indent) .. "local " .. table_concat(declarations, ", ") .. "\n" .. result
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

local function decompileImpl(script, config, providedBytecode, recoveryEmission, holder)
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
    if holder then holder.diagnostics = diagnostics end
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
    decoded.recoveryEmission = recoveryEmission == true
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
-- Text that means part of the output is a placeholder or a guess. Matched outside string literals.
local RECONSTRUCTION_MARKERS = {
    {"velox_unverified_capture_map", "Unresolved closure capture mapping"},
    {"velox_missing_child_proto", "Missing child prototype"},
    {"velox_diagnostic:", "Control-flow or reconstruction diagnostic"},
    {"velox_unsupported_opcode", "Unsupported bytecode opcode"},
    {"velox_unresolved", "Unresolved constant or operand"},
    {"__velox_invalid_register", "Invalid register operand"},
    {"(not implemented)", "Unimplemented reconstruction operation"},
    {"failed reconstruction", "Failed reconstruction placeholder"},
    {"invalid constant", "Invalid constant placeholder"},
    {"userdata cannot be represented", "Unrepresentable value"},
    {"unknown type:", "Unrepresentable value type"},
    {"reference removed", "Runtime reference removed from output"},
    {"ssa variable", "SSA placeholder variable"},
    {"failed to build cfg", "Control-flow graph construction failed"},
    {"failed to build ssa", "SSA reconstruction failed"},
    {"failed to structure block", "Control-flow block structuring failed"},
    {"buildcfgfromproto returned", "Control-flow graph construction failed"},
    {"buildssa returned", "SSA reconstruction failed"},
    {"structureblock returned", "Control-flow block structuring failed"},
    {"blocks[1] is nil", "Entry block is missing"},
}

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
        local equals = source:match("^%[(=*)%[", at)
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
            local nextSpecial = source:find("[\"'`%[%-]", index + 1) or (length + 1)
            output[#output + 1] = source:sub(index, nextSpecial - 1)
            index = nextSpecial
        end
    end

    return table.concat(output)
end

local function findUnresolvedReconstructionMarker(source)
    local lowered = string.lower(maskLuaStringLiterals(tostring(source or "")))
    for _, marker in ipairs(RECONSTRUCTION_MARKERS) do
        if lowered:find(marker[1], 1, true) then
            return marker[2]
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

    local holder = {}
    local ok, result = pcall(decompileImpl, script, config, providedBytecode, false, holder)
    if ok and type(result) == "string" then
        local diagnostics = holder.diagnostics or {}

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
            local retryHolder = {}
            local retryOk, retrySource = pcall(decompileImpl, script, config, providedBytecode, true, retryHolder)
            local retryDiagnostics = retryHolder.diagnostics or {}

            diagnostics.recoveryAttempted = true
            diagnostics.recoverySelected = "original emission retained"
            if retryOk and type(retrySource) == "string"
                and isCleanVeloxCandidate(retrySource, retryDiagnostics) then
                result = retrySource
                diagnostics = retryDiagnostics
                diagnostics.recoveryAttempted = true
                diagnostics.recoverySelected = "state-loop emission selected"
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
        end
        LastDecompileDiagnostics = diagnostics
        return result
    end

    if not ok then
        LastDecompileDiagnostics = holder.diagnostics or {}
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
generateCode = function(insn, insnData, strings, regValues, trackedValues, proto, regNames, regContents, upvalueMapping, block, pendingSelfCalls)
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
	local function getReg(r)

		r = tonumber(r) or r
		if not isValidRegisterOperand(r) then
			return noteInvalidRegister(r)
		end
        local stableName = regNames[r] or ("r" .. tostring(r))
        regNames[r] = stableName
        regValues[r] = true
        regValues[stableName] = true
        return stableName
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
        return getReg(r)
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
	elseif n == "LOADK" or n == "LOADKX" then
		if insnData.consumedByInlining then
			return nil
		end
		local index = n == "LOADKX" and auxWord or D
		local constEntry = proto.constants and proto.constants[(index or -1) + 1]
		local val
		if constEntry and (constEntry.type == "table" or constEntry.type == "table+k") then
			val = tableTemplateLiteral(constEntry)
		elseif constEntry and constEntry.type == "class" then
			local className = constEntry.className and constEntry.className.value
			val = "nil --[[velox_unresolved_constant: class " .. tostring(className):gsub("[^%w_]", "_") .. "]]"
		else
			val = constantLiteral(constEntry) or UNRESOLVED_CONSTANT
		end
		updateRegContent(A, val)
		if regValues[A] then
			return declRegNew(A) .. val
		end
		return declReg(A) .. val
	elseif n == "MOVE" then
		if A == B then
			return nil
		end
		local content = getRegContent(B)
		if content and type(content) == "string" then
			if content:match("tostring[.%[]") or content:match("tonumber[.%[]") or content:match("type[.%[]") or
			   content:match("typeof[.%[]") or content:match("print[.%[]") or content:match("assert[.%[]") or
			   content:match("error[.%[]") or content:match("ipairs[.%[]") or content:match("pairs[.%[]") then
				content = nil
			end
		end
		updateRegContent(A, content)
		if regValues[A] then
			return declRegNew(A) .. getReg(B)
		end
		return declReg(A) .. getReg(B)
	elseif n == "GETGLOBAL" then
		local s = resolveConstString(proto and proto.constants, auxWord)
		local ref = s and formatGlobalRef(s) or ("__velox_unresolved_K[" .. tostring(auxWord) .. "]")
		if regValues[A] then
			return declRegNew(A) .. ref
		end
		return declReg(A) .. ref
	elseif n == "SETGLOBAL" then
		local s = resolveConstString(proto and proto.constants, auxWord)
		local ref = s and formatGlobalRef(s) or ("__velox_unresolved_K[" .. tostring(auxWord) .. "]")
		return ref .. " = " .. getReg(A)
	elseif n == "GETUPVAL" then
		local upvalName = getUpvalName(B)
		updateRegContent(A, upvalName)
		if regValues[A] then
			return declRegNew(A) .. (upvalName or "nil")
		end
		return declReg(A) .. (upvalName or "nil")
	elseif n == "SETUPVAL" then
		local upvalName = getUpvalName(B)
		return (upvalName or "nil") .. " = " .. getReg(A)
	elseif n == "GETIMPORT" then
		if insnData.consumedByInlining then
			return nil
		end
		local path = insnData.importPath or decodeAux(insn, auxWord, strings, proto and proto.constants)
		if not path or path == "" then
			updateRegContent(A, nil)
			if regValues[A] then
				return declRegNew(A) .. UNRESOLVED_CONSTANT
			end
			return declReg(A) .. UNRESOLVED_CONSTANT
		end
		-- Names that are not identifiers (custom compilers) need bracket syntax.
		local parts, plain = {}, true
		for position = 1, bit_rshift(auxWord or 0, 30) do
			local index = bit_band(bit_rshift(auxWord, 30 - position * 10), 0x3FF)
			local part = resolveConstString(proto and proto.constants, index)
			parts[position] = part
			if part and not isValidIdentifier(part) then plain = false end
		end
		if not plain and not insnData.importPath and #parts == bit_rshift(auxWord, 30) then
			path = formatGlobalRef(parts[1])
			for position = 2, #parts do path = formatFieldAccess(path, parts[position]) end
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
		local base = getReg(B)
		local index = getReg(C)
		local expr = (base or "nil") .. "[" .. (index or "nil") .. "]"
		updateRegContent(A, expr)
		if regValues[A] then
			return declRegNew(A) .. expr
		end
		return declReg(A) .. expr
	elseif n == "SETTABLE" then
		return getReg(B) .. "[" .. getReg(C) .. "] = " .. getReg(A)
	elseif n == "GETTABLEKS" or n == "GETUDATAKS" then
		if n == "GETUDATAKS" then auxWord = bit_band(auxWord or 0, 0xFFFF) end
		local s = resolveConstString(proto and proto.constants, auxWord)
		local base = getReg(B)
		local expr
		if s and isValidIdentifier(s) then
			expr = base .. "." .. s
		else
			local key = s and quoteString(s) or ("__velox_unresolved_K[" .. tostring(auxWord) .. "]")
			expr = base .. "[" .. key .. "]"
		end
		updateRegContent(A, nil)
		if regValues[A] then
			return declRegNew(A) .. expr
		end
		return declReg(A) .. expr
	elseif n == "PROPERTYCHAIN" then
		local fields = insn.fields or {}
		local base = getReg(B)
		local expr = base
		for _, field in ipairs(fields) do
			if field and isValidIdentifier(field) then
				expr = expr .. "." .. field
			else
				local key = field and quoteString(field) or ("__velox_unresolved_K[" .. tostring(field) .. "]")
				expr = expr .. "[" .. key .. "]"
			end
		end
		updateRegContent(A, expr)
		local lastField = fields[#fields]

		if regValues[A] then
			return declRegNew(A) .. expr
		end
		return declReg(A) .. expr
	elseif n == "SETTABLEKS" or n == "SETUDATAKS" then
		if n == "SETUDATAKS" then auxWord = bit_band(auxWord or 0, 0xFFFF) end
		local s = resolveConstString(proto and proto.constants, auxWord)
		local base = getReg(B)
		if s and isValidIdentifier(s) then
			return base .. "." .. s .. " = " .. getReg(A)
		else
			local key = s and quoteString(s) or ("__velox_unresolved_K[" .. tostring(auxWord) .. "]")
			return base .. "[" .. key .. "] = " .. getReg(A)
		end
	elseif n == "GETTABLEN" then
		if regValues[A] then
			return declRegNew(A) .. getReg(B) .. "[" .. tostring(C + 1) .. "]"
		end
		return declReg(A) .. getReg(B) .. "[" .. tostring(C + 1) .. "]"
	elseif n == "SETTABLEN" then
		return getReg(B) .. "[" .. tostring(C + 1) .. "] = " .. getReg(A)
	elseif n == "NAMECALL" or n == "NAMECALLUDATA" then
		local keyIndex = auxWord
		if n == "NAMECALLUDATA" then keyIndex = bit_band(auxWord or 0, 0xFFFF) end
		local methodName = insnData.methodName or resolveConstString(proto and proto.constants, keyIndex)
		local unresolvedKey = nil
		if not methodName then
			unresolvedKey = "__velox_unresolved_K[" .. tostring(keyIndex) .. "]"
		end
		local obj = getReg(B)

		if obj and (tonumber(obj) or obj == "true" or obj == "false" or obj == "nil") then
			obj = "r" .. tostring(B)
		end

		pendingSelfCalls[A] = {obj = obj, method = methodName, unresolvedKey = unresolvedKey, pc = insnData.pc}
		if B >= A + 2 then
			local receiver = getReg(A + 1)
			pendingSelfCalls[A].obj = receiver
			return receiver .. " = " .. obj
		end
		return nil
	elseif n == "CALL" or n == "CALLFB" then
		local pendingSelf = pendingSelfCalls[A]
		pendingSelfCalls[A] = nil
		local args = {}
		local first = pendingSelf and (A + 2) or (A + 1)
		if B == 0 then
			local multret = pendingSelfCalls.multret
			if multret and multret.reg >= first then
				for register = first, multret.reg - 1 do
					args[#args + 1] = getReg(register)
				end
				args[#args + 1] = multret.expr
				pendingSelfCalls.multret = nil
			else
				args[#args + 1] = "nil --[[velox_unresolved_constant: variable argument list]]"
			end
		else
			for register = first, A + B - 1 do
				args[#args + 1] = getReg(register)
			end
		end
		local callee
		if pendingSelf then
			local method = pendingSelf.method
			if method and isValidIdentifier(method) then
				callee = pendingSelf.obj .. ":" .. method
			else
				table_insert(args, 1, pendingSelf.obj)
				local key = method and quoteString(method) or pendingSelf.unresolvedKey
				callee = pendingSelf.obj .. "[" .. key .. "]"
			end
		else
			callee = getReg(A)
		end
		local callStr = callee .. "(" .. table_concat(args, ", ") .. ")"
		if C == 0 then
			pendingSelfCalls.multret = {reg = A, expr = callStr}
			return nil
		elseif C == 1 then
			return callStr
		end
		local rets = {}
		for offset = 0, C - 2 do
			rets[#rets + 1] = getReg(A + offset)
		end
		return table_concat(rets, ", ") .. " = " .. callStr
	elseif n == "RETURN" then
		local rets = {}
		local multret = B == 0 and pendingSelfCalls.multret or nil
		if B == 0 and (not multret or multret.reg < A) then
			return "return --[[velox_unresolved_constant: variable result list]]"
		end
		local last = multret and (multret.reg - 1) or (A + B - 2)
		for register = A, last do
			rets[#rets + 1] = getReg(register)
		end
		if multret then
			rets[#rets + 1] = multret.expr
			pendingSelfCalls.multret = nil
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
			return declRegNew(A) .. getReg(B) .. " " .. op .. " " .. getReg(C)
		end
		return declReg(A) .. getReg(B) .. " " .. op .. " " .. getReg(C)
	elseif n == "ADDK" or n == "SUBK" or n == "MULK" or n == "DIVK" or n == "MODK" or n == "POWK" then
		local op = arithOpSymbols[n:sub(1, -2)]
		local num = resolveConstNumber(proto and proto.constants, C)
		if num ~= nil then
			if regValues[A] then
				return declRegNew(A) .. getReg(B) .. " " .. op .. " " .. numberLiteral(num)
			end
			return declReg(A) .. getReg(B) .. " " .. op .. " " .. numberLiteral(num)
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
		local const = constantLiteral(proto and proto.constants and proto.constants[C + 1])
		if const then
			if regValues[A] then
				return declRegNew(A) .. getReg(B) .. " " .. op .. " " .. const
			end
			return declReg(A) .. getReg(B) .. " " .. op .. " " .. const
		else
			if regValues[A] then
				return declRegNew(A) .. getReg(B) .. " " .. op .. " nil  -- invalid constant"
			end
			return declReg(A) .. getReg(B) .. " " .. op .. " nil  -- invalid constant"
		end
	elseif n == "CONCAT" then
		local parts = {}
		for register = B, C do
			parts[#parts + 1] = getReg(register)
		end
		local expr = #parts > 0 and table_concat(parts, " .. ") or UNRESOLVED_CONSTANT
		if regValues[A] then
			return declRegNew(A) .. expr
		end
		return declReg(A) .. expr
	elseif n == "NOT" then
		if regValues[A] then
			return declRegNew(A) .. "not " .. getReg(B)
		end
		return declReg(A) .. "not " .. getReg(B)
	elseif n == "MINUS" then
		if regValues[A] then
			return declRegNew(A) .. "-" .. getReg(B)
		end
		return declReg(A) .. "-" .. getReg(B)
	elseif n == "LENGTH" then
		if regValues[A] then
			return declRegNew(A) .. "#" .. getReg(B)
		end
		return declReg(A) .. "#" .. getReg(B)
	elseif n == "NEWTABLE" then
		if regValues[A] then
			return declRegNew(A) .. "{}"
		end
		return declReg(A) .. "{}"
	elseif n == "DUPTABLE" then
		local constEntry = proto and proto.constants and proto.constants[D + 1]
		local literal = "{} --[[velox_unresolved_constant]]"
		if constEntry and (constEntry.type == "table+k" or constEntry.type == "table") then
			literal = tableTemplateLiteral(constEntry)
		end
		if regValues[A] then
			return declRegNew(A) .. literal
		end
		return declReg(A) .. literal
	elseif n == "SETLIST" then
		local start = tonumber(auxWord) or 1
		local tableName = getReg(A)
		if C == 0 then
			local multret = pendingSelfCalls.multret
			if not multret or multret.reg < B then
				return "-- VELOX_DIAGNOSTIC: SETLIST expects a variable-length value that was not found"
			end
			pendingSelfCalls.multret = nil
			local values = {}
			for register = B, multret.reg - 1 do
				values[#values + 1] = getReg(register)
			end
			values[#values + 1] = multret.expr
			return "do local __velox_pack = table.pack(" .. table_concat(values, ", ") .. ") table.move(__velox_pack, 1, __velox_pack.n, "
				.. tostring(start) .. ", " .. tableName .. ") end"
		end
		local targets, values = {}, {}
		local statements = {}
		for offset = 0, C - 2 do
			targets[#targets + 1] = tableName .. "[" .. tostring(start + offset) .. "]"
			values[#values + 1] = getReg(B + offset)
			if #targets == 8 or offset == C - 2 then
				statements[#statements + 1] = table_concat(targets, ", ") .. " = " .. table_concat(values, ", ")
				targets, values = {}, {}
			end
		end
		if #statements == 0 then
			return nil
		end
		return table_concat(statements, "; ")
	elseif n == "FORNPREP" or n == "FORNLOOP" or n == "FORGPREP" or n == "FORGPREP_INEXT" or n == "FORGPREP_NEXT" or n == "FORGLOOP" then
		return nil
	elseif n == "GETVARARGS" then
		if B == 0 then
			pendingSelfCalls.multret = {reg = A, expr = "..."}
			return nil
		end
		local targets = {}
		for i = 0, B - 2 do
			targets[#targets + 1] = getReg(A + i)
		end
		if #targets == 0 then
			return nil
		end
		return table_concat(targets, ", ") .. " = ..."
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
				return declRegNew(A) .. getReg(B) .. " // " .. numberLiteral(num)
			end
			return declReg(A) .. getReg(B) .. " // " .. numberLiteral(num)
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
				return declRegNew(A) .. numberLiteral(num) .. " " .. op .. " " .. getReg(C)
			end
			return declReg(A) .. numberLiteral(num) .. " " .. op .. " " .. getReg(C)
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
		local const = num ~= nil and tostring(num) or ("__velox_unresolved_K[" .. tostring(idx) .. "]")
		return "if " .. getReg(A) .. " " .. cond .. " " .. const .. " then"
	elseif n == "JUMPXEQKS" then
		local idx = bit_band(auxWord, 0x00FFFFFF)
		local notFlag = bit_rshift(auxWord, 31)
		local cond = notFlag and "~=" or "=="
		local s = resolveConstString(proto and proto.constants, idx)
		local const = s and quoteString(s) or ("__velox_unresolved_K[" .. tostring(idx) .. "]")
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
	elseif n == "CAPTURE" then
		return nil
	elseif n == "COVERAGE" then
		return nil
	elseif n == "NEWCLASSMEMBER" then
		if B ~= 0 then
			return "-- VELOX_DIAGNOSTIC: private class member #" .. tostring(bit_band(auxWord or 0, 0xFF))
				.. " has no source representation (value in " .. getReg(C) .. ")"
		end
		local s = resolveConstString(proto and proto.constants, auxWord)
		if s and isValidIdentifier(s) then
			return getReg(A) .. "." .. s .. " = " .. getReg(C)
		else
			local key = s and quoteString(s) or ("__velox_unresolved_K[" .. tostring(auxWord) .. "]")
			return getReg(A) .. "[" .. key .. "] = " .. getReg(C)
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
            if strings[strIdx] == nil then
                constants[i] = Constant.new("invalid", nil)
            else
                constants[i] = Constant.new("string", strings[strIdx])
            end
            addDebugCommentf("parseConstants: Constant %d = string [idx=%d]", i, strIdx)
        elseif constType == 4 then
            local importId = readBoundedU32(pos)
            if importId == nil then return fail("import id is truncated", pos) end
            pos = pos + 4
            local partCount = bit32.rshift(importId, 30)
            local parts = {}
            local complete = partCount > 0
            for j = 1, partCount do
                local shift = 30 - j * 10
                local shifted = bit32.band(bit32.rshift(importId, shift), 1023)
                local ref = constants[shifted + 1]
                if ref and ref.type == "string" then
                    parts[j] = ref.value
                else
                    parts[j] = ""
                    complete = false
                end
            end
            local importPath = table.concat(parts, ".")
            constants[i] = Constant.new("import", complete and importPath or "")
            addDebugCommentf("parseConstants: Constant %d = import(%s)", i, importPath)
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
    if proto.parameterCount > proto.maxStackSize then
        table_insert(proto.parseWarnings, string.format(
            "Parameter count %d exceeds the frame size %d.", proto.parameterCount, proto.maxStackSize))
    end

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
    for constantIndex, const in ipairs(constants) do
        if const.type == "invalid" then
            table_insert(proto.parseWarnings, string.format("Constant %d has an invalid string reference.", constantIndex - 1))
        elseif const.type == "closure" and const.value >= protoIndex then
            table_insert(proto.parseWarnings, string.format("Constant %d refers to prototype %d, which is not loaded before this one.",
                constantIndex - 1, const.value))
            const.value = -1
        end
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
        if childId >= protoIndex then
            table_insert(proto.parseWarnings, string.format("Child %d refers to prototype %d, which is not loaded before this one.",
                k - 1, childId))
            childId = -1
        end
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
	if encodingKey ~= 1 and encodingKey ~= 203 then
		table_insert(entryProto.parseWarnings, string.format(
			"Opcode encoding key %d is non-standard and was inferred from the first instruction; verify the output.", encodingKey))
	end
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
    -- Set false to restore the original V36 export filenames.
    nameFilesAfterGame = true,
    outputFile = "Decompiled_GameScripts_V36.txt",
    sourceOutputFile = "Decompiled_GameScripts_V36_Source.txt",
    exportCombinedSource = true,
    includeSourceInReport = false,
    artifactFolder = "VeloxDecompiler_V36_Artifacts",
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
    includeUncertainScripts = false,

    frameBudgetSeconds = 0.004,
    inventoryYieldEvery = 64,
    progressUpdateEvery = 16,
    progressUpdateIntervalSeconds = 0.4,
    interScriptYieldSeconds = 0.012,
    inspectorRefreshIntervalSeconds = 0.75,
    maxExcludedDetails = 50,
    autoStart = true,
}

local LEGACY_EXPORT_NAMES = {
    outputFile = "Decompiled_GameScripts_V36.txt",
    sourceOutputFile = "Decompiled_GameScripts_V36_Source.txt",
    artifactFolder = "VeloxDecompiler_V36_Artifacts",
    artifactFallbackPrefix = "VeloxDecompiler_V36_",
}

local function getCurrentPlaceIdString()
    local ok, placeId = pcall(function()
        return game.PlaceId
    end)
    local numericId = ok and tonumber(placeId) or nil
    if numericId and numericId > 0 then
        return string.format("%.0f", numericId)
    end
    return "Unknown"
end

local function sanitizeExperienceName(rawName)
    if type(rawName) ~= "string" then
        return nil
    end

    -- Bracketed labels such as [UPD], [NEW], and [UPDATE] are tags, not title text.
    local cleaned = rawName:gsub("%b[]", " ")
    cleaned = cleaned:gsub("[%c]", " ")

    -- Keep only ASCII letters and digits. This removes emoji, punctuation, and
    -- filesystem-sensitive symbols while preserving readable word boundaries.
    local words = {}
    for word in cleaned:gmatch("[%a%d]+") do
        if word ~= "" then
            words[#words + 1] = word:sub(1, 1):upper() .. word:sub(2):lower()
        end
    end

    local compactName = table.concat(words)
    compactName = compactName:sub(1, 72)
    if compactName == "" then
        return nil
    end

    local lowered = string.lower(compactName)
    if lowered == "game" or lowered == "roblox" or lowered == "place"
        or lowered == "unknown" or lowered == "untitled" or lowered == "experience" then
        return nil
    end
    return compactName
end

local function getRobloxExperienceName(placeIdString)
    local candidates = {}

    local numericPlaceId = tonumber(placeIdString)
    if numericPlaceId and numericPlaceId > 0 then
        local serviceOk, marketplaceService = pcall(function()
            return game:GetService("MarketplaceService")
        end)
        if serviceOk and marketplaceService then
            -- Prefer the current async API. Keep the deprecated method as a
            -- protected compatibility fallback for older client environments.
            local infoOk, productInfo = pcall(function()
                return marketplaceService:GetProductInfoAsync(numericPlaceId)
            end)
            if not infoOk or type(productInfo) ~= "table" or type(productInfo.Name) ~= "string" then
                infoOk, productInfo = pcall(function()
                    return marketplaceService:GetProductInfo(numericPlaceId)
                end)
            end
            if infoOk and type(productInfo) == "table" and type(productInfo.Name) == "string" then
                candidates[#candidates + 1] = productInfo.Name
            end
        end
    end

    -- game.Name is a best-effort secondary source if MarketplaceService is unavailable.
    local gameNameOk, gameName = pcall(function()
        return game.Name
    end)
    if gameNameOk and type(gameName) == "string" then
        candidates[#candidates + 1] = gameName
    end

    for _, candidate in ipairs(candidates) do
        local sanitized = sanitizeExperienceName(candidate)
        if sanitized then
            return sanitized
        end
    end
    return nil
end

local function resolveExportFileNames(nameFilesAfterGame)
    if nameFilesAfterGame ~= true then
        DecompilerSettings.outputFile = LEGACY_EXPORT_NAMES.outputFile
        DecompilerSettings.sourceOutputFile = LEGACY_EXPORT_NAMES.sourceOutputFile
        DecompilerSettings.artifactFolder = LEGACY_EXPORT_NAMES.artifactFolder
        return {
            outputFile = LEGACY_EXPORT_NAMES.outputFile,
            sourceOutputFile = LEGACY_EXPORT_NAMES.sourceOutputFile,
            artifactFolder = LEGACY_EXPORT_NAMES.artifactFolder,
            artifactFallbackPrefix = LEGACY_EXPORT_NAMES.artifactFallbackPrefix,
        }
    end

    local placeIdString = getCurrentPlaceIdString()
    local experienceName = getRobloxExperienceName(placeIdString)
    local namePart = experienceName or ("Place" .. placeIdString)
    local stem = "Decompiled" .. namePart
    local resolved = {
        outputFile = stem .. ".txt",
        sourceOutputFile = stem .. "_Source.txt",
        artifactFolder = stem .. "_Artifacts",
        -- Used only when the executor cannot create/write inside a folder.
        artifactFallbackPrefix = stem .. "_Artifacts_",
    }

    DecompilerSettings.outputFile = resolved.outputFile
    DecompilerSettings.sourceOutputFile = resolved.sourceOutputFile
    DecompilerSettings.artifactFolder = resolved.artifactFolder
    return resolved
end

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

local function newRemoteInventory()
    return {
        total = 0, unavailable = 0, paths = {},
        RemoteEvent = 0, RemoteFunction = 0, UnreliableRemoteEvent = 0,
    }
end

local DecompilerState = {
    status = "READY",
    superseded = false,
    recoveryAttempts = 0,
    recoveryAccepted = 0,
    postScanQueued = 0,
    postScanAttempts = 0,
    postScanAccepted = 0,
    postScanRejected = 0,
    remotes = newRemoteInventory(),
    telemetry = nil,
    sourceExportPath = nil,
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
    uncertainIncluded = 0,
    exported = 0,
    partials = 0,
    duplicates = 0,
    failures = 0,
    activity = "Ready to scan game-specific scripts.",
    lastOutput = nil,
    records = {},
}

local DecompilerUI = {connections = {}}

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

-- Monochrome design tokens: neutral grays only.
local Theme = {
    background = Color3.fromRGB(12, 12, 12),
    header = Color3.fromRGB(18, 18, 18),
    surface = Color3.fromRGB(23, 23, 23),
    raised = Color3.fromRGB(34, 34, 34),
    hover = Color3.fromRGB(48, 48, 48),
    border = Color3.fromRGB(54, 54, 54),
    strong = Color3.fromRGB(100, 100, 100),
    text = Color3.fromRGB(245, 245, 245),
    muted = Color3.fromRGB(172, 172, 172),
    dim = Color3.fromRGB(132, 132, 132),
    primaryHover = Color3.fromRGB(214, 214, 214),
}

-- Status meaning is carried by a glyph plus a word, never by color.
local STATUS_MARKS = {
    VALIDATED = {"✓", "VALIDATED"},
    PARTIAL = {"!", "PARTIAL"},
    FAILED = {"✕", "FAILED"},
    DUPLICATE_SKIPPED = {"=", "DUPLICATE"},
    READY = {"○", "READY"},
    SCANNING = {"●", "RUNNING"},
    RECOVERING = {"◐", "RECOVERING"},
    STOPPING = {"■", "STOPPING"},
    COMPLETE = {"✓", "COMPLETED"},
    CANCELLED = {"■", "CANCELLED"},
    ERROR = {"✕", "ERROR"},
}

local function statusMark(status)
    local mark = STATUS_MARKS[status] or {"?", tostring(status or "UNKNOWN")}
    return mark[1] .. " " .. mark[2]
end

-- Roblox text objects truncate very long strings, so long text is shown in pages.
local TEXT_PAGE_BYTES = 12000
local TEXT_PAGE_LINES = 300
local INSPECTOR_PAGE_SIZE = 25

local function paginateText(text)
    local pages = {}
    local first, length = 1, #text
    while first <= length do
        local last = math.min(length, first + TEXT_PAGE_BYTES - 1)
        local lines, cursor, lineEnd = 0, first, nil
        while lines < TEXT_PAGE_LINES do
            local newline = string.find(text, "\n", cursor, true)
            if not newline or newline > last then break end
            lineEnd = newline
            lines += 1
            cursor = newline + 1
        end
        if lines >= TEXT_PAGE_LINES then
            last = lineEnd
        elseif last < length then
            if lineEnd and lineEnd - first >= TEXT_PAGE_BYTES / 2 then
                last = lineEnd
            else
                -- Do not split a UTF-8 sequence.
                while last > first do
                    local nextByte = string.byte(text, last + 1)
                    if nextByte and nextByte >= 128 and nextByte <= 191 then
                        last -= 1
                    else
                        break
                    end
                end
            end
        end
        pages[#pages + 1] = {first, last}
        first = last + 1
    end
    if #pages == 0 then
        pages[1] = {1, 0}
    end
    return pages
end

local function copyToClipboard(text)
    local providers = {}
    local function add(fn)
        if type(fn) == "function" then
            providers[#providers + 1] = fn
        end
    end
    add(DecompilerEnvironment.setclipboard)
    add(DecompilerEnvironment.toclipboard)
    add(setclipboard)
    add(toclipboard)
    local synLibrary = DecompilerEnvironment.syn or (type(syn) == "table" and syn or nil)
    if type(synLibrary) == "table" then
        add(synLibrary.write_clipboard)
    end
    for _, provider in ipairs(providers) do
        if pcall(provider, text) then
            return true
        end
    end
    return false
end

local TweenService = game:GetService("TweenService")

local Kit = {styles = setmetatable({}, {__mode = "k"})}

function Kit.create(className, parent, properties)
    local object = Instance.new(className)
    for property, value in pairs(properties or {}) do
        pcall(function()
            object[property] = value
        end)
    end
    object.Parent = parent
    return object
end

function Kit.tween(instance, duration, properties)
    local ok, tween = pcall(function()
        return TweenService:Create(
            instance,
            TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
            properties
        )
    end)
    if ok and tween then
        tween:Play()
        return tween
    end
    for property, value in pairs(properties) do
        pcall(function() instance[property] = value end)
    end
    return nil
end

function Kit.corner(parent, radius)
    Kit.create("UICorner", parent, {CornerRadius = UDim.new(0, radius)})
end

function Kit.stroke(parent, color)
    return Kit.create("UIStroke", parent, {
        Color = color or Theme.border,
        Thickness = 1,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    })
end

function Kit.frame(parent, properties)
    local merged = {BackgroundTransparency = 1, BorderSizePixel = 0}
    for key, value in pairs(properties or {}) do
        merged[key] = value
    end
    return Kit.create("Frame", parent, merged)
end

function Kit.label(parent, text, properties)
    local merged = {
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Text = text,
        TextSize = 11,
        TextColor3 = Theme.text,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center,
        TextWrapped = true,
    }
    for key, value in pairs(properties or {}) do
        merged[key] = value
    end
    return Kit.create("TextLabel", parent, merged)
end

function Kit.paint(button)
    local state = Kit.styles[button]
    if not state then return end
    local background, textColor = Theme.raised, Theme.text
    if state.disabled then
        background, textColor = Theme.surface, Theme.dim
    elseif state.selected then
        background, textColor = Theme.text, Theme.background
        if state.hovered then background = Theme.primaryHover end
    elseif state.hovered then
        background = Theme.hover
    end
    button.TextColor3 = textColor
    Kit.tween(button, 0.1, {BackgroundColor3 = background})
end

function Kit.button(parent, text, properties)
    local merged = {
        Text = text,
        TextSize = 11,
        Font = Enum.Font.GothamBold,
        TextColor3 = Theme.text,
        BackgroundColor3 = Theme.raised,
        BorderSizePixel = 0,
        AutoButtonColor = false,
        TextWrapped = true,
    }
    for key, value in pairs(properties or {}) do
        merged[key] = value
    end
    local button = Kit.create("TextButton", parent, merged)
    Kit.corner(button, 6)
    Kit.stroke(button, Theme.border)
    Kit.styles[button] = {selected = false, disabled = false, hovered = false}
    local function hover(value)
        local state = Kit.styles[button]
        if state then
            state.hovered = value
            Kit.paint(button)
        end
    end
    button.MouseEnter:Connect(function() hover(true) end)
    button.MouseLeave:Connect(function() hover(false) end)
    button.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.Touch then hover(true) end
    end)
    button.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.Touch then hover(false) end
    end)
    return button
end

function Kit.setState(button, key, value)
    local state = Kit.styles[button]
    if state and state[key] ~= value then
        state[key] = value
        Kit.paint(button)
    end
end

function Kit.stack(parent, gap, padding)
    Kit.create("UIListLayout", parent, {
        Padding = UDim.new(0, gap),
        SortOrder = Enum.SortOrder.LayoutOrder,
    })
    if padding then
        Kit.create("UIPadding", parent, {
            PaddingTop = UDim.new(0, padding),
            PaddingBottom = UDim.new(0, padding),
            PaddingLeft = UDim.new(0, padding),
            PaddingRight = UDim.new(0, padding),
        })
    end
end

-- A row of equally sized buttons.
function Kit.row(parent, labels, properties)
    local row = Kit.frame(parent, properties)
    local count, gap = #labels, 6
    local buttons = {}
    for index, text in ipairs(labels) do
        buttons[index] = Kit.button(row, text, {
            Position = UDim2.new((index - 1) / count, (index - 1) * gap / count, 0, 0),
            Size = UDim2.new(1 / count, -gap * (count - 1) / count, 1, 0),
        })
    end
    return buttons, row
end

function Kit.scroll(parent, properties)
    local merged = {
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 4,
        ScrollBarImageColor3 = Theme.strong,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollingDirection = Enum.ScrollingDirection.Y,
    }
    for key, value in pairs(properties or {}) do
        merged[key] = value
    end
    return Kit.create("ScrollingFrame", parent, merged)
end

function Kit.card(parent, title, order)
    local card = Kit.frame(parent, {
        BackgroundTransparency = 0,
        BackgroundColor3 = Theme.surface,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        LayoutOrder = order,
    })
    Kit.corner(card, 8)
    Kit.stroke(card)
    Kit.stack(card, 4, 9)
    Kit.label(card, title, {
        Size = UDim2.new(1, 0, 0, 12),
        TextSize = 9,
        Font = Enum.Font.GothamBold,
        TextColor3 = Theme.dim,
        LayoutOrder = 1,
    })
    return card
end

function Kit.body(card, order, properties)
    local merged = {
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        TextYAlignment = Enum.TextYAlignment.Top,
        TextColor3 = Theme.muted,
        TextSize = 11,
        LayoutOrder = order,
    }
    for key, value in pairs(properties or {}) do
        merged[key] = value
    end
    return Kit.label(card, "", merged)
end

-- Scrollable, selectable, paged text with its own pager.
function Kit.pagedText(parent, connect, top, bottom)
    local scroll = Kit.scroll(parent, {
        Position = UDim2.new(0, 10, 0, top),
        Size = UDim2.new(1, -20, 1, -(top + bottom + 36)),
        BackgroundTransparency = 0,
        BackgroundColor3 = Theme.surface,
    })
    Kit.corner(scroll, 8)
    Kit.stroke(scroll)
    local box = Kit.create("TextBox", scroll, {
        Position = UDim2.fromOffset(8, 8),
        Size = UDim2.new(1, -16, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Text = "",
        TextColor3 = Theme.text,
        TextSize = 11,
        Font = Enum.Font.Code,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top,
        TextWrapped = true,
        TextEditable = false,
        ClearTextOnFocus = false,
        MultiLine = true,
    })
    local pager = Kit.frame(parent, {
        Position = UDim2.new(0, 10, 1, -(bottom + 30)),
        Size = UDim2.new(1, -20, 0, 28),
    })
    local previous = Kit.button(pager, "‹ Previous", {Size = UDim2.new(0.3, 0, 1, 0)})
    local position = Kit.label(pager, "Page 1 / 1", {
        Position = UDim2.new(0.3, 0, 0, 0),
        Size = UDim2.new(0.4, 0, 1, 0),
        TextXAlignment = Enum.TextXAlignment.Center,
        TextColor3 = Theme.muted,
        TextSize = 10,
    })
    local following = Kit.button(pager, "Next ›", {
        Position = UDim2.new(0.7, 0, 0, 0),
        Size = UDim2.new(0.3, 0, 1, 0),
    })

    local view = {text = "", pages = {{1, 0}}, page = 1}

    function view.show(page)
        view.page = math.clamp(page, 1, #view.pages)
        local range = view.pages[view.page]
        local shown = pcall(function()
            box.Text = string.sub(view.text, range[1], range[2])
        end)
        if not shown then
            pcall(function()
                box.Text = "This page could not be displayed. The complete text is still in the exported file."
            end)
        end
        position.Text = string.format("Page %d / %d", view.page, #view.pages)
        local paged = #view.pages > 1
        pager.Visible = paged
        scroll.Size = UDim2.new(1, -20, 1, -(top + bottom + (paged and 36 or 0)))
        Kit.setState(previous, "disabled", view.page <= 1)
        Kit.setState(following, "disabled", view.page >= #view.pages)
        scroll.CanvasPosition = Vector2.new(0, 0)
    end

    -- Unchanged text is left alone so a refresh never moves the reader's scroll position.
    function view.setText(text)
        if text ~= view.text then
            view.text = text
            view.pages = paginateText(text)
            view.show(1)
        end
    end

    connect(previous.Activated, function() view.show(view.page - 1) end)
    connect(following.Activated, function() view.show(view.page + 1) end)
    return view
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
    local status = state or (DecompilerState.running and "SCANNING" or "READY")
    if DecompilerState.running and DecompilerState.stopRequested
        and (status == "SCANNING" or status == "RECOVERING") then
        status = "STOPPING"
    end
    DecompilerState.status = status

    local ok, renderError = pcall(function()
        if not DecompilerUI.gui or not DecompilerUI.gui.Parent then
            return
        end
        DecompilerUI.render()
        local now = os.clock()
        local due = not DecompilerState.running
            or (now - lastInspectorUiRefreshAt) >= (DecompilerSettings.inspectorRefreshIntervalSeconds or 0.6)
        if due and DecompilerUI.inspectorVisible() then
            lastInspectorUiRefreshAt = now
            DecompilerUI.refreshInspector()
        end
    end)
    if not ok and DecompilerUI.lastRenderError ~= tostring(renderError) then
        DecompilerUI.lastRenderError = tostring(renderError)
        warn("[Velox Decompiler] Interface update failed: " .. DecompilerUI.lastRenderError)
    end
end

local function disconnectDecompilerUi()
    for _, connection in ipairs(DecompilerUI.connections) do
        pcall(function() connection:Disconnect() end)
    end
    DecompilerUI.connections = {}
end

local function buildDashboardView(view, connect, showView)
    local scroll = Kit.scroll(view, {Size = UDim2.fromScale(1, 1)})
    Kit.stack(scroll, 8, 10)

    local actions = Kit.row(scroll, {"Start / Rescan", "Stop"}, {
        Size = UDim2.new(1, 0, 0, 34), LayoutOrder = 1,
    })
    local startButton, stopButton = actions[1], actions[2]
    Kit.setState(startButton, "selected", true)

    local navigation = Kit.row(scroll, {"Inspector", "Report", "Remotes", "Options"}, {
        Size = UDim2.new(1, 0, 0, 30), LayoutOrder = 2,
    })

    local profileCard = Kit.card(scroll, "PERFORMANCE PROFILE", 3)
    local profiles = Kit.row(profileCard, {"SAFE", "BALANCED", "FAST"}, {
        Size = UDim2.new(1, 0, 0, 28), LayoutOrder = 2,
    })

    local grid = Kit.frame(scroll, {Size = UDim2.new(1, 0, 0, 150), LayoutOrder = 4})
    Kit.create("UIGridLayout", grid, {
        CellSize = UDim2.new(0.5, -3, 0, 46),
        CellPadding = UDim2.fromOffset(6, 6),
        SortOrder = Enum.SortOrder.LayoutOrder,
    })
    local values = {}
    local stats = {
        {"found", "SCRIPTS FOUND"}, {"processed", "UNIQUE PROCESSED"},
        {"validated", "✓ VALIDATED"}, {"partial", "! PARTIAL"},
        {"failed", "✕ FAILED"}, {"duplicates", "= DUPLICATES"},
    }
    for order, stat in ipairs(stats) do
        local card = Kit.frame(grid, {
            BackgroundTransparency = 0, BackgroundColor3 = Theme.surface, LayoutOrder = order,
        })
        Kit.corner(card, 8)
        Kit.stroke(card)
        Kit.label(card, stat[2], {
            Position = UDim2.fromOffset(9, 5), Size = UDim2.new(1, -18, 0, 12),
            TextSize = 9, Font = Enum.Font.GothamBold, TextColor3 = Theme.dim,
        })
        values[stat[1]] = Kit.label(card, "0", {
            Position = UDim2.fromOffset(9, 20), Size = UDim2.new(1, -18, 0, 20),
            TextSize = 16, Font = Enum.Font.GothamBold,
        })
    end

    local recovery = Kit.body(Kit.card(scroll, "RECOVERY", 5), 2)
    local remotes = Kit.body(Kit.card(scroll, "REMOTE INVENTORY", 6), 2)
    local telemetry = Kit.body(Kit.card(scroll, "TELEMETRY (HEARTBEAT)", 7), 2)
    local activity = Kit.body(Kit.card(scroll, "ACTIVITY", 8), 2, {Font = Enum.Font.Code, TextSize = 10})
    local footnote = Kit.body(Kit.card(scroll, "SCOPE", 9), 2, {TextSize = 10})

    connect(startButton.Activated, function()
        if not DecompilerState.running and type(DecompilerEnvironment.startAutoDecompile) == "function" then
            task.spawn(DecompilerEnvironment.startAutoDecompile)
        end
    end)
    connect(stopButton.Activated, function()
        if DecompilerState.running and not DecompilerState.stopRequested then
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
    local destinations = {"inspector", "report", "remotes", "options"}
    for index, button in ipairs(navigation) do
        connect(button.Activated, function() showView(destinations[index]) end)
    end
    local modes = {"SAFE", "BALANCED", "FAST"}
    for index, button in ipairs(profiles) do
        connect(button.Activated, function()
            applyPerformanceProfile(modes[index])
            DecompilerUI.render()
        end)
    end

    local function formatNumber(value, pattern)
        if type(value) ~= "number" then
            return "unavailable"
        end
        return string.format(pattern, value)
    end

    return function()
        local state = DecompilerState
        Kit.setState(startButton, "disabled", state.running)
        Kit.setState(stopButton, "disabled", not state.running or state.stopRequested)
        for index, button in ipairs(profiles) do
            Kit.setState(button, "selected", DecompilerSettings.performanceMode == modes[index])
        end

        values.found.Text = string.format("%d", state.localScripts + state.moduleScripts)
        values.processed.Text = string.format("%d", state.exported + state.partials + state.failures)
        values.validated.Text = tostring(state.exported)
        values.partial.Text = tostring(state.partials)
        values.failed.Text = tostring(state.failures)
        values.duplicates.Text = tostring(state.duplicates)

        recovery.Text = string.format(
            "During decompile: %d attempted, %d accepted\nPost-scan (%s): %d of %d attempted, %d accepted, %d rejected",
            state.recoveryAttempts, state.recoveryAccepted,
            DecompilerSettings.enablePostScanRecovery and ("on, limit " .. tostring(DecompilerSettings.postScanRecoveryMaxAttempts)) or "off",
            state.postScanAttempts, state.postScanQueued, state.postScanAccepted, state.postScanRejected
        )
        local inventory = state.remotes
        remotes.Text = string.format(
            "%d total\nRemoteEvent %d  |  RemoteFunction %d  |  Unreliable %d",
            inventory.total, inventory.RemoteEvent, inventory.RemoteFunction, inventory.UnreliableRemoteEvent
        )
        local sample = state.telemetry
        if sample then
            telemetry.Text = string.format(
                "FPS (est.): %s  |  average frame: %s\nLua heap: %s  |  total memory: %s",
                formatNumber(sample.fps, "%.1f"), formatNumber(sample.averageMs, "%.1f ms"),
                formatNumber(sample.heapMb, "%.1f MB"), formatNumber(sample.totalMb, "%.1f MB")
            )
        else
            telemetry.Text = "No samples yet. Measured only while a scan runs."
        end
        activity.Text = state.activity
        footnote.Text = string.format(
            "%d LocalScripts, %d ModuleScripts (%d uncertain). Excluded: system %d, non-game %d, uncertain %d.\nValidated means syntax and reconstruction checks passed; behaviour is not verified.",
            state.localScripts, state.moduleScripts, state.uncertainIncluded,
            state.systemExcluded, state.nonGameExcluded, state.uncertainSkipped
        )
    end
end

local function describeDiagnostics(record)
    local lines = {}
    local function add(label, value)
        if value ~= nil and value ~= "" then
            lines[#lines + 1] = label .. ": " .. tostring(value)
        end
    end
    add("Reason", record.reason)
    add("Failure stage", record.failureStage)
    for _, warning in ipairs(record.parserWarnings or {}) do
        add("Parser", warning)
    end
    for _, warning in ipairs(record.cfgWarnings or {}) do
        add("Control flow", warning)
    end
    add("Native fallback reason", record.nativeFallbackReason)
    add("Native backend error", record.nativeBackendError)
    if record.recoveryAttempted then
        add("Recovery", record.recoverySelected or "attempted")
    end
    if record.postScanRecoveryAttempted then
        add("Post-scan recovery", record.postScanRecoverySelected or "attempted")
    end
    if record.uncertain then
        add("Ownership", "uncertain: no matching Starter* template")
    end
    for _, artifact in ipairs(record.artifactPaths or {}) do
        add("Artifact", artifact)
    end
    if #lines == 0 then
        lines[1] = "No reconstruction warnings were recorded. Syntax validation does not prove runtime equivalence."
    end
    return table.concat(lines, "\n")
end

local function buildInspectorView(view, connect, showView)
    local listPanel = Kit.frame(view, {Size = UDim2.fromScale(1, 1)})
    local detailPanel = Kit.frame(view, {Size = UDim2.fromScale(1, 1), Visible = false})

    local top = Kit.row(listPanel, {"← Dashboard", "Refresh"}, {
        Position = UDim2.fromOffset(10, 6), Size = UDim2.new(1, -20, 0, 28),
    })
    local filterModes = {"ALL", "VALIDATED", "PARTIAL", "FAILED"}
    local filterNames = {"All", "✓ Validated", "! Partial", "✕ Failed"}
    local filters = Kit.row(listPanel, filterNames, {
        Position = UDim2.fromOffset(10, 40), Size = UDim2.new(1, -20, 0, 34),
    })
    for _, button in ipairs(filters) do
        button.TextSize = 10
    end
    local list = Kit.scroll(listPanel, {
        Position = UDim2.fromOffset(10, 80), Size = UDim2.new(1, -20, 1, -86),
    })
    local summary = Kit.label(listPanel, "", {
        Position = UDim2.fromOffset(20, 90), Size = UDim2.new(1, -40, 0, 32),
        TextSize = 11, TextColor3 = Theme.muted, TextXAlignment = Enum.TextXAlignment.Center,
        Visible = false,
    })
    Kit.stack(list, 4)
    local pager = Kit.frame(listPanel, {
        Position = UDim2.new(0, 10, 1, -36), Size = UDim2.new(1, -20, 0, 28),
    })
    local previous = Kit.button(pager, "‹ Previous", {Size = UDim2.new(0.3, 0, 1, 0)})
    local position = Kit.label(pager, "Page 1 / 1", {
        Position = UDim2.new(0.3, 0, 0, 0), Size = UDim2.new(0.4, 0, 1, 0),
        TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = Theme.muted, TextSize = 10,
    })
    local following = Kit.button(pager, "Next ›", {
        Position = UDim2.new(0.7, 0, 0, 0), Size = UDim2.new(0.3, 0, 1, 0),
    })

    local toolbar = Kit.row(detailPanel, {"← List", "Source", "Diagnostics", "Copy"}, {
        Position = UDim2.fromOffset(10, 6), Size = UDim2.new(1, -20, 0, 28),
    })
    local detailTop = {toolbar[1], toolbar[4]}
    local tabs = {toolbar[2], toolbar[3]}
    for _, button in ipairs(toolbar) do
        button.TextSize = 10
    end
    local detailTitle = Kit.label(detailPanel, "", {
        Position = UDim2.fromOffset(10, 39), Size = UDim2.new(1, -20, 0, 16),
        Font = Enum.Font.GothamBold, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd,
    })
    local detailMeta = Kit.label(detailPanel, "", {
        Position = UDim2.fromOffset(10, 56), Size = UDim2.new(1, -20, 0, 14),
        TextSize = 9, TextColor3 = Theme.muted, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd,
    })
    local detailText = Kit.pagedText(detailPanel, connect, 74, 6)
    detailText.show(1)

    local filterIndex, listPage = 1, 1
    local rows, rowRecords = {}, {}
    local selected, tab = nil, 1

    local function detailSource(record)
        local origin = record.duplicateRecord or record
        if origin.sourceGenerated == true and type(origin.sourceText) == "string" and origin.sourceText ~= "" then
            return origin.sourceText
        end
        return nil
    end

    local function renderDetail()
        local record = selected
        if not record then return end
        detailTitle.Text = statusMark(record.status) .. "  " .. tostring(record.path or "<unknown>")
        local origin = record.duplicateRecord or record
        detailMeta.Text = string.format(
            "%s | %s | syntax: %s | %d bytes | %s proto(s)",
            tostring(record.kind or "Script"),
            tostring(origin.backend or "not run"),
            tostring(origin.syntaxStatus or "unknown"),
            tonumber(origin.bytecodeBytes) or 0,
            tostring(origin.prototypeCount or origin.protoCount or "?")
        )
        for index, button in ipairs(tabs) do
            Kit.setState(button, "selected", index == tab)
        end
        local source = detailSource(record)
        if tab == 1 then
            if source then
                detailText.setText(source)
            elseif record.duplicateOf then
                detailText.setText("Identical bytecode to " .. record.duplicateOf .. ", which produced no source. See that script.")
            else
                detailText.setText("No reconstructed source is available for this script. See Diagnostics for the reason.")
            end
        else
            local diagnostics = describeDiagnostics(record)
            if record.duplicateRecord then
                diagnostics = diagnostics .. "\n\nSource and backend shown are from the identical script:\n"
                    .. tostring(record.duplicateRecord.path) .. "\n\n" .. describeDiagnostics(record.duplicateRecord)
            end
            detailText.setText(diagnostics)
        end
    end

    local function openRecord(record)
        selected, tab = record, 1
        detailTop[2].Text = "Copy"
        listPanel.Visible = false
        detailPanel.Visible = true
        renderDetail()
    end

    local function rowAt(index)
        local row = rows[index]
        if row then return row end
        local button = Kit.button(list, "", {Size = UDim2.new(1, -6, 0, 40), LayoutOrder = index})
        row = {
            button = button,
            title = Kit.label(button, "", {
                Position = UDim2.fromOffset(9, 4), Size = UDim2.new(1, -18, 0, 16),
                Font = Enum.Font.GothamBold, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd,
            }),
            path = Kit.label(button, "", {
                Position = UDim2.fromOffset(9, 21), Size = UDim2.new(1, -18, 0, 14),
                TextSize = 9, TextColor3 = Theme.muted, TextWrapped = false,
                TextTruncate = Enum.TextTruncate.AtEnd,
            }),
        }
        rows[index] = row
        connect(button.Activated, function()
            if rowRecords[index] then openRecord(rowRecords[index]) end
        end)
        return row
    end

    -- Rows are pooled and relabelled, so large result sets never rebuild the list.
    local function refresh()
        if selected then renderDetail() end
        local records = DecompilerState.records or {}
        local counts = {#records, 0, 0, 0}
        local matching = {}
        local wanted = filterModes[filterIndex]
        for _, record in ipairs(records) do
            for index = 2, 4 do
                if record.status == filterModes[index] then
                    counts[index] += 1
                end
            end
            if wanted == "ALL" or record.status == wanted then
                matching[#matching + 1] = record
            end
        end
        for index, button in ipairs(filters) do
            button.Text = filterNames[index] .. "\n" .. tostring(counts[index])
            Kit.setState(button, "selected", index == filterIndex)
        end
        local pageCount = math.max(1, math.ceil(#matching / INSPECTOR_PAGE_SIZE))
        listPage = math.clamp(listPage, 1, pageCount)
        local offset = (listPage - 1) * INSPECTOR_PAGE_SIZE
        for index = 1, INSPECTOR_PAGE_SIZE do
            local record = matching[offset + index]
            rowRecords[index] = record
            if record then
                local row = rowAt(index)
                row.title.Text = statusMark(record.status) .. "  " .. tostring(record.name or "<unnamed>")
                row.path.Text = tostring(record.path or "<unknown>")
                row.button.Visible = true
            elseif rows[index] then
                rows[index].button.Visible = false
            end
        end
        position.Text = string.format("Page %d / %d", listPage, pageCount)
        pager.Visible = pageCount > 1
        list.Size = UDim2.new(1, -20, 1, pageCount > 1 and -122 or -86)
        Kit.setState(previous, "disabled", listPage <= 1)
        Kit.setState(following, "disabled", listPage >= pageCount)
        summary.Visible = #matching == 0
        if #records == 0 then
            summary.Text = "No results yet. The list fills as scripts finish."
        elseif #matching == 0 then
            summary.Text = "No scripts match this filter."
        end
    end

    connect(top[1].Activated, function() showView("dashboard") end)
    connect(top[2].Activated, refresh)
    for index, button in ipairs(filters) do
        connect(button.Activated, function()
            filterIndex, listPage = index, 1
            list.CanvasPosition = Vector2.new(0, 0)
            refresh()
        end)
    end
    connect(previous.Activated, function()
        listPage -= 1
        list.CanvasPosition = Vector2.new(0, 0)
        refresh()
    end)
    connect(following.Activated, function()
        listPage += 1
        list.CanvasPosition = Vector2.new(0, 0)
        refresh()
    end)
    connect(detailTop[1].Activated, function()
        detailPanel.Visible = false
        listPanel.Visible = true
        selected = nil
        detailText.setText("")
        refresh()
    end)
    connect(detailTop[2].Activated, function()
        local source = selected and detailSource(selected)
        if not source then
            detailTop[2].Text = "No source"
        elseif copyToClipboard(source) then
            detailTop[2].Text = "✓ Copied"
        else
            detailTop[2].Text = "No clipboard"
        end
    end)
    for index, button in ipairs(tabs) do
        connect(button.Activated, function()
            tab = index
            renderDetail()
        end)
    end

    local function reset()
        selected = nil
        detailText.setText("")
        detailPanel.Visible = false
        listPanel.Visible = true
    end

    return refresh, reset
end

local function buildRemoteListing()
    local inventory = DecompilerState.remotes
    if inventory.total == 0 then
        return "No client-visible RemoteEvent, RemoteFunction, or UnreliableRemoteEvent has been found by a scan yet."
    end
    local lines = {string.format("%d client-visible remote(s); %d path(s) could not be built.",
        inventory.total, inventory.unavailable), ""}
    for _, path in ipairs(inventory.paths) do
        lines[#lines + 1] = path
    end
    return table.concat(lines, "\n")
end

-- One viewer serves the diagnostic report and the remote inventory.
local function buildTextView(view, connect, showView)
    local top = Kit.row(view, {"← Dashboard", "Copy all"}, {
        Position = UDim2.fromOffset(10, 6), Size = UDim2.new(1, -20, 0, 28),
    })
    local title = Kit.label(view, "", {
        Position = UDim2.fromOffset(10, 38), Size = UDim2.new(1, -20, 0, 14),
        TextSize = 9, TextColor3 = Theme.muted, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd,
    })
    local text = Kit.pagedText(view, connect, 56, 6)
    text.show(1)
    local mode, full = "report", ""

    local function render(newMode)
        mode = newMode or mode
        if mode == "report" then
            full = DecompilerState.lastOutput or "No report is available yet. Start a scan to generate the output."
            title.Text = "Saved as " .. DecompilerSettings.outputFile
        else
            full = buildRemoteListing()
            title.Text = "Read only. Also listed in the combined source export."
        end
        top[2].Text = "Copy all"
        text.setText(full)
    end

    connect(top[1].Activated, function() showView("dashboard") end)
    connect(top[2].Activated, function()
        if copyToClipboard(full) then
            top[2].Text = "✓ Copied"
        else
            top[2].Text = "Clipboard unavailable"
        end
    end)
    return render
end

local function buildOptionsView(view, connect, showView)
    local scroll = Kit.scroll(view, {Size = UDim2.fromScale(1, 1)})
    Kit.stack(scroll, 6, 10)
    local back = Kit.button(scroll, "← Dashboard", {Size = UDim2.new(1, 0, 0, 30), LayoutOrder = 1})
    Kit.label(scroll, "Changes apply when the next scan starts.", {
        Size = UDim2.new(1, 0, 0, 18), TextSize = 10, TextColor3 = Theme.muted, LayoutOrder = 2,
    })

    local function optionRow(order, name, buttonWidth)
        local row = Kit.frame(scroll, {
            BackgroundTransparency = 0, BackgroundColor3 = Theme.surface,
            Size = UDim2.new(1, 0, 0, 40), LayoutOrder = order,
        })
        Kit.corner(row, 8)
        Kit.stroke(row)
        Kit.label(row, name, {
            Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -(buttonWidth + 26), 1, 0),
        })
        return Kit.button(row, "", {
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -8, 0.5, 0),
            Size = UDim2.fromOffset(buttonWidth, 28),
        })
    end

    local backendButton = optionRow(3, "Decompiler backend", 112)
    local toggles = {
        {"enablePostScanRecovery", "Post-scan partial recovery"},
        {"exportCombinedSource", "Combined source export"},
        {"exportIndividualSources", "Individual source files"},
        {"includeSourceInReport", "Embed source in report"},
        {"exportRawBytecode", "Raw bytecode export"},
        {"exportDisassembly", "Disassembly export"},
        {"includeUncertainScripts", "Uncertain-ownership scripts"},
        {"nameFilesAfterGame", "Game-based export names"},
    }
    local toggleButtons = {}
    for index, toggle in ipairs(toggles) do
        toggleButtons[index] = optionRow(3 + index, toggle[2], 56)
    end
    Kit.label(scroll, "Post-scan recovery retries only partial Velox results, up to the attempt limit, and accepts a result only when it passes the same checks. A single native executor call cannot be interrupted.", {
        Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
        TextSize = 10, TextColor3 = Theme.dim, LayoutOrder = 4 + #toggles,
    })

    local backendLabels = {velox = "Velox only", fallback = "Auto fallback", native_first = "Native first"}
    local function refresh()
        backendButton.Text = backendLabels[DecompilerSettings.backendMode] or backendLabels.fallback
        for index, toggle in ipairs(toggles) do
            local enabled = DecompilerSettings[toggle[1]] == true
            toggleButtons[index].Text = enabled and "ON" or "OFF"
            Kit.setState(toggleButtons[index], "selected", enabled)
        end
    end
    refresh()

    connect(back.Activated, function() showView("dashboard") end)
    connect(backendButton.Activated, function()
        local modes = {"velox", "fallback", "native_first"}
        local current = table.find(modes, DecompilerSettings.backendMode) or 1
        DecompilerSettings.backendMode = modes[(current % #modes) + 1]
        if not DecompilerState.running then
            Config.nativeBackendMode = DecompilerSettings.backendMode
        end
        refresh()
    end)
    for index, toggle in ipairs(toggles) do
        connect(toggleButtons[index].Activated, function()
            DecompilerSettings[toggle[1]] = not DecompilerSettings[toggle[1]]
            refresh()
            DecompilerUI.render()
        end)
    end
    return refresh
end

local function buildDecompilerGui()
    if DecompilerUI.gui and DecompilerUI.gui.Parent then
        return true
    end

    disconnectDecompilerUi()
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

    local gui = Kit.create("ScreenGui", parent, {
        Name = "VeloxAutoDecompilerUI",
        ResetOnSpawn = false,
        IgnoreGuiInset = true,
        DisplayOrder = 9999,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    })

    local HEADER, STRIP = 40, 28
    local expandedSize = UDim2.new(0.94, 0, 0.92, 0)
    local panel = Kit.frame(gui, {
        Name = "Panel",
        AnchorPoint = Vector2.new(0.5, 0),
        Position = UDim2.new(0.5, 0, 0.04, 0),
        Size = expandedSize,
        BackgroundTransparency = 0,
        BackgroundColor3 = Theme.background,
        Active = true,
        ClipsDescendants = true,
    })
    Kit.corner(panel, 10)
    Kit.stroke(panel, Theme.strong)
    Kit.create("UISizeConstraint", panel, {
        MinSize = Vector2.new(260, 0),
        MaxSize = Vector2.new(520, 580),
    })

    local header = Kit.frame(panel, {
        Name = "Header",
        Size = UDim2.new(1, 0, 0, HEADER),
        BackgroundTransparency = 0,
        BackgroundColor3 = Theme.header,
        Active = true,
    })
    Kit.label(header, "VELOX HUB", {
        Position = UDim2.fromOffset(12, 4), Size = UDim2.new(1, -60, 0, 18),
        TextSize = 13, Font = Enum.Font.GothamBold,
    })
    Kit.label(header, "Decompiler V36", {
        Position = UDim2.fromOffset(12, 22), Size = UDim2.new(1, -60, 0, 14),
        TextSize = 10, TextColor3 = Theme.muted,
    })
    local minimize = Kit.button(header, "–", {
        Position = UDim2.new(1, -40, 0, 6), Size = UDim2.fromOffset(30, 28), TextSize = 14,
    })

    -- Status and progress stay visible on every screen, even when minimized.
    local strip = Kit.frame(panel, {
        Name = "Status", Position = UDim2.fromOffset(0, HEADER), Size = UDim2.new(1, 0, 0, STRIP),
    })
    local status = Kit.label(strip, statusMark("READY"), {
        Position = UDim2.fromOffset(12, 3), Size = UDim2.new(0.5, -12, 0, 18),
        Font = Enum.Font.GothamBold,
    })
    local progress = Kit.label(strip, "Ready  0 / 0", {
        Position = UDim2.new(0.5, 0, 0, 3), Size = UDim2.new(0.5, -12, 0, 18),
        TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = Theme.muted, TextSize = 10,
    })
    local track = Kit.frame(strip, {
        Position = UDim2.new(0, 12, 1, -5), Size = UDim2.new(1, -24, 0, 3),
        BackgroundTransparency = 0, BackgroundColor3 = Theme.border,
    })
    local fill = Kit.frame(track, {
        Size = UDim2.new(0, 0, 1, 0), BackgroundTransparency = 0, BackgroundColor3 = Theme.text,
    })

    local content = Kit.frame(panel, {
        Name = "Content",
        Position = UDim2.fromOffset(0, HEADER + STRIP),
        Size = UDim2.new(1, 0, 1, -(HEADER + STRIP)),
    })
    local views = {}
    for _, name in ipairs({"dashboard", "inspector", "text", "options"}) do
        views[name] = Kit.frame(content, {
            Name = name, Size = UDim2.fromScale(1, 1), Visible = name == "dashboard",
        })
    end

    local renderDashboard, refreshInspector, resetInspector, renderText, refreshOptions
    local textMode = "report"
    local function showView(name)
        local frameName = name
        if name == "report" or name == "remotes" then
            frameName = "text"
            textMode = name
            renderText(name)
        elseif name == "inspector" then
            resetInspector()
            refreshInspector()
        elseif name == "options" then
            refreshOptions()
        else
            renderDashboard()
        end
        for viewName, view in pairs(views) do
            view.Visible = viewName == frameName
        end
    end

    renderDashboard = buildDashboardView(views.dashboard, connect, showView)
    refreshInspector, resetInspector = buildInspectorView(views.inspector, connect, showView)
    renderText = buildTextView(views.text, connect, showView)
    refreshOptions = buildOptionsView(views.options, connect, showView)

    local function render()
        local current, total = DecompilerState.current, DecompilerState.total
        local state = DecompilerState.status or "READY"
        status.Text = statusMark(state)
        progress.Text = string.format("%s  %d / %d", tostring(DecompilerState.phase or "Ready"), current, total)
        local ratio = 0
        if total > 0 then
            ratio = math.clamp(current / total, 0, 1)
        elseif state == "COMPLETE" then
            ratio = 1
        end
        if DecompilerUI.barTween then
            pcall(function() DecompilerUI.barTween:Cancel() end)
        end
        DecompilerUI.barTween = Kit.tween(fill, 0.14, {Size = UDim2.new(ratio, 0, 1, 0)})
        if views.dashboard.Visible then
            renderDashboard()
        end
    end

    connect(minimize.Activated, function()
        local expanded = content.Visible
        content.Visible = not expanded
        minimize.Text = expanded and "+" or "–"
        Kit.tween(panel, 0.16, {
            Size = expanded and UDim2.new(0.94, 0, 0, HEADER + STRIP) or expandedSize,
        })
    end)

    local userInputService = game:GetService("UserInputService")
    local dragInput, dragStart, startPosition

    local function clampedPosition(deltaX, deltaY)
        local xScale, yScale = startPosition.X.Scale, startPosition.Y.Scale
        local xOffset = startPosition.X.Offset + deltaX
        local yOffset = startPosition.Y.Offset + deltaY
        local screen = gui.AbsoluteSize
        if screen and screen.X > 0 and screen.Y > 0 then
            local center = math.clamp(xScale * screen.X + xOffset, 60, math.max(60, screen.X - 60))
            local upper = math.clamp(yScale * screen.Y + yOffset, 0, math.max(0, screen.Y - HEADER))
            xOffset = center - xScale * screen.X
            yOffset = upper - yScale * screen.Y
        end
        return UDim2.new(xScale, xOffset, yScale, yOffset)
    end

    connect(header.InputBegan, function(input)
        if dragInput == nil and (input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch) then
            dragInput = input
            dragStart = input.Position
            startPosition = panel.Position
        end
    end)
    connect(userInputService.InputChanged, function(input)
        if dragInput and (input == dragInput or (input.UserInputType == Enum.UserInputType.MouseMovement
            and dragInput.UserInputType == Enum.UserInputType.MouseButton1)) then
            local delta = input.Position - dragStart
            panel.Position = clampedPosition(delta.X, delta.Y)
        end
    end)
    connect(userInputService.InputEnded, function(input)
        if dragInput and (input == dragInput or (input.UserInputType == Enum.UserInputType.MouseButton1
            and dragInput.UserInputType == Enum.UserInputType.MouseButton1)) then
            dragInput = nil
        end
    end)

    DecompilerUI.gui = gui
    DecompilerUI.render = render
    DecompilerUI.refreshInspector = refreshInspector
    DecompilerUI.inspectorVisible = function()
        return content.Visible and views.inspector.Visible
    end
    DecompilerUI.renderReportPage = function()
        if views.text.Visible and textMode == "report" then
            renderText("report")
        end
    end

    render()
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
        expression = "game:GetService(" .. quoteString(rootName) .. ")"
    else
        expression = "game:FindFirstChild(" .. quoteString(rootName) .. ")"
    end

    for _, name in ipairs(segments) do
        if name:match("^[%a_][%w_]*$") and not REMOTE_PATH_RESERVED_WORDS[name] then
            expression = expression .. "." .. name
        else
            expression = expression .. "[" .. quoteString(name) .. "]"
        end
    end
    return expression
end

local GAME_SCRIPT_ROOT_SERVICES = {
    ReplicatedFirst = true,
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
            if isSystemPlayerClone(instance, character) then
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

-- Names of Roblox default scripts. Only consulted for the optional uncertain-ownership
-- scan; scripts confirmed by a Starter* template are never filtered by name.
local ROBLOX_DEFAULT_SCRIPT_NAMES = {
    PlayerModule = true, PlayerScriptsLoader = true, CameraModule = true, ControlModule = true,
    RbxCharacterSounds = true, ChatScript = true, ChatMain = true, BubbleChat = true, Chat = true,
    Freecam = true, FreecamScript = true, Animate = true, Health = true, Sound = true,
}

local function hasDefaultScriptName(instance)
    local current = instance
    while current and current ~= game and current.ClassName ~= "Player" do
        if ROBLOX_DEFAULT_SCRIPT_NAMES[current.Name] then return true end
        current = current.Parent
    end
    return false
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
	for _, marker in ipairs(RECONSTRUCTION_MARKERS) do
		if lowered:find(marker[1], 1, true) then
			table_insert(issues, "Reconstruction marker detected: " .. marker[2])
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

-- Only Velox's header and capture notes are cosmetic. Warning comments stay, because they
-- mark where code is missing or unverified, and nothing else is reflowed, so multi-line
-- strings in native output are exported byte for byte.
local function stripGeneratedSourceAnnotations(source)
    if type(source) ~= "string" then
        return ""
    end
    local position = 1
    while position <= #source do
        local lineEnd = source:find("\n", position, true) or (#source + 1)
        local line = source:sub(position, lineEnd - 1)
        if not (line:match("^%-%- VELOX_SOURCE_RECONSTRUCTION:") or line:match("^%-%- Debug names recovered:")
            or line:match("^%-%- %[DEBUG%]") or line:match("^%s*$")) then
            break
        end
        position = lineEnd + 1
    end
    local body = source:sub(position)
    if body:sub(1, 17) ~= "-- VELOX_BACKEND:" then
        body = body:gsub(" %-%-%[%[ captures: [^\n]-%]%] \n", "\n")
    end
    return (body:gsub("%s+$", ""))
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
                    DecompilerState.telemetry = {
                        fps = telemetry.totalFrameSeconds > 0
                            and telemetry.frameSamples / telemetry.totalFrameSeconds or nil,
                        averageMs = telemetry.frameSamples > 0
                            and (telemetry.totalFrameSeconds / telemetry.frameSamples) * 1000 or nil,
                        heapMb = telemetry.luaHeapCurrentMb,
                        totalMb = telemetry.totalMemoryCurrentMb,
                    }
                    if DecompilerUI.render then
                        pcall(DecompilerUI.render)
                    end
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
    DecompilerState.uncertainIncluded = 0
    DecompilerState.exported = 0
    DecompilerState.partials = 0
    DecompilerState.duplicates = 0
    DecompilerState.failures = 0
    DecompilerState.records = {}
    DecompilerState.recoveryAttempts = 0
    DecompilerState.recoveryAccepted = 0
    DecompilerState.postScanQueued = 0
    DecompilerState.postScanAttempts = 0
    DecompilerState.postScanAccepted = 0
    DecompilerState.postScanRejected = 0
    DecompilerState.remotes = newRemoteInventory()
    DecompilerState.telemetry = nil
    DecompilerState.sourceExportPath = nil
    DecompilerState.lastOutput = nil
    DecompilerState.current = 0
    DecompilerState.total = 0
end

local RUN_SETTINGS = {
    "backendMode", "exportCombinedSource", "exportIndividualSources", "exportRawBytecode",
    "exportDisassembly", "includeSourceInReport", "enablePostScanRecovery", "enableAlternateRecovery",
    "includePrototypeInspector", "includeExcludedPaths", "includeVerboseDiagnostics",
    "postScanRecoveryMaxAttempts", "includeUncertainScripts", "nameFilesAfterGame",
}

local function restoreIdleConfig()
    Config.cooperativeYieldFn = nil
    Config.nativeBackendMode = DecompilerSettings.backendMode or "fallback"
    Config.enableAlternateRecovery = DecompilerSettings.enableAlternateRecovery == true
    Config.includePrototypeInspector = DecompilerSettings.includePrototypeInspector == true
end

local function startAutoDecompile()
    if DecompilerState.running then
        return false, "A decompilation scan is already running."
    end
    if DecompilerState.superseded then
        return false, "This Velox instance was replaced by a newer one."
    end
    -- Claim the run before metadata lookup, which may yield on MarketplaceService.
    DecompilerState.running = true
    DecompilerState.stopRequested = false
    local namingEnabledForRun = DecompilerSettings.nameFilesAfterGame == true
    local exportNames = resolveExportFileNames(namingEnabledForRun)
    if DecompilerState.superseded then
        DecompilerState.running = false
        return false, "This Velox instance was replaced by a newer one."
    end
    if DecompilerState.stopRequested then
        DecompilerState.running = false
        return false, "Decompilation was cancelled before scanning started."
    end

    local guiBuilt, guiBuildError = pcall(buildDecompilerGui)
    if not guiBuilt then
        warn("[Velox Decompiler] GUI creation failed: " .. tostring(guiBuildError))
    end
    applyPerformanceProfile(DecompilerSettings.performanceMode)

    -- Read once, so changing an option mid-scan cannot alter or misreport this run.
    local run = {}
    for _, key in ipairs(RUN_SETTINGS) do
        run[key] = DecompilerSettings[key]
    end
    -- Keep this run's export paths and recorded option consistent even if the
    -- setting is changed from the UI while MarketplaceService is responding.
    run.nameFilesAfterGame = namingEnabledForRun

    Config.nativeBackendMode = run.backendMode
    Config.enableAlternateRecovery = run.enableAlternateRecovery == true
    Config.includePrototypeInspector = run.includePrototypeInspector == true
    local function unavailable(message, detail)
        DecompilerState.running = false
        restoreIdleConfig()
        updateDecompilerGui("Unavailable", 0, 0, message, "ERROR")
        return false, detail
    end
    local decompileFunction = DecompilerEnvironment.decompile
    if type(decompileFunction) ~= "function" then
        return unavailable("Decompiler core is unavailable. Reload the complete file.", "Decompiler core is unavailable.")
    end
    if type(writefile) ~= "function" then
        return unavailable("This executor does not provide writefile().", "writefile() is unavailable.")
    end
    resetDecompilerStats()

    task.spawn(function()

        local workerArtifacts = {
            output = {}, partialOutput = {}, excludedDetails = {}, failures = {},
            disassemblyDiagnostics = {}, records = {},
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
        local prototypeSections = {}
        local artifactFolderAvailable = false
        if type(isfolder) == "function" then
            local folderOk, exists = pcall(isfolder, exportNames.artifactFolder)
            artifactFolderAvailable = folderOk and exists == true
        end
        if not artifactFolderAvailable and type(makefolder) == "function" then
            local folderOk = pcall(makefolder, exportNames.artifactFolder)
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
                path = exportNames.artifactFolder .. "/" .. fileName
            else
                path = exportNames.artifactFallbackPrefix .. fileName
            end
            local saved, saveError = pcall(writefile, path, payload)
            if not saved and artifactFolderAvailable then
                local fallbackPath = exportNames.artifactFallbackPrefix .. fileName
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
                "VELOX HUB DECOMPILER V36 - RECONSTRUCTED SOURCE EXPORT",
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

        local function sectionTitle(kind, path, status, nativeUsed, recovered, uncertain)
            local title = "\n\n===== [" .. tostring(kind) .. "] " .. tostring(path) .. " | " .. status
            if nativeUsed then title ..= " | NATIVE BACKEND" end
            if recovered then title ..= " | RECOVERED" end
            if uncertain then title ..= " | UNCERTAIN OWNERSHIP" end
            return title .. " ====="
        end

        local successfulBytecode = {}
        local partialBytecode = {}
        local failedBytecode = {}
        local recordsByBytecode = {}
        local remotePaths = {}
        DecompilerState.remotes.paths = remotePaths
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

        -- An instance reparented while the walk yields must not be queued twice.
        local queuedTargets = {}
        local function addTarget(instance, classification, uncertain)
            if queuedTargets[instance] then return end
            queuedTargets[instance] = true
            targets[#targets + 1] = {
                instance = instance,
                path = getSafePath(instance),
                kind = classification,
                uncertain = uncertain,
            }
            if classification == "LocalScript" then
                DecompilerState.localScripts += 1
            elseif classification == "ModuleScript" then
                DecompilerState.moduleScripts += 1
            end
            if uncertain then
                DecompilerState.uncertainIncluded += 1
            end
        end

        local function processInventoryInstance(instance, scanGameScripts, rootName)
            inventoryInstances += 1
            DecompilerState.instances = inventoryInstances

            local remoteClassName = getRemoteClassName(instance)
            if remoteClassName then
                remoteCount += 1
                local inventory = DecompilerState.remotes
                inventory.total += 1
                inventory[remoteClassName] += 1
                local remotePath = buildRemoteSourcePath(instance)
                if remotePath then
                    remotePaths[#remotePaths + 1] = remotePath
                else
                    remotePathFailures += 1
                    inventory.unavailable += 1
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
                    if run.includeExcludedPaths and #excludedDetails < DecompilerSettings.maxExcludedDetails then
                        excludedDetails[#excludedDetails + 1] = string.format(
                            "-- [Script] %s | Excluded: classification error: %s",
                            getSafePath(instance), tostring(classifyError)
                        )
                    end
                end
                if eligible then
                    addTarget(instance, classification, false)
                elseif classification == "uncertain" and run.includeUncertainScripts
                    and not hasDefaultScriptName(instance) then
                    addTarget(instance, excludedKind, true)
                elseif classification then
                    DecompilerState.filteredScripts += 1
                    if classification == "system" then
                        DecompilerState.systemExcluded += 1
                    elseif classification == "thirdParty" or classification == "nonGame" then
                        DecompilerState.nonGameExcluded += 1
                    elseif classification == "uncertain" then
                        DecompilerState.uncertainSkipped += 1
                    end

                    if run.includeExcludedPaths and #excludedDetails < DecompilerSettings.maxExcludedDetails then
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
                            if run.includeExcludedPaths and #excludedDetails < DecompilerSettings.maxExcludedDetails then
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
                    if run.includeExcludedPaths and #excludedDetails < DecompilerSettings.maxExcludedDetails then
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
        -- Confirmed scripts first, so identical bytecode is attributed to a confirmed one.
        table.sort(targets, function(a, b)
            if a.uncertain ~= b.uncertain then return not a.uncertain end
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
            local artifactBase = nil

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
                artifactBase = string_format("%04d_%s_%s", index,
                    sanitizeArtifactName(item.kind), sanitizeArtifactName(item.path))
                if run.exportRawBytecode and rawBytecode then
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
                Config.includePrototypeInspector = run.includePrototypeInspector == true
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
                if run.includePrototypeInspector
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
                if run.includePrototypeInspector and type(coreDiagnostics.prototypeReport) == "string" then
                    prototypeSections[#prototypeSections + 1] = string_format("\n\n-- [%s] %s\n%s",
                        item.kind, item.path, coreDiagnostics.prototypeReport)
                end
                if run.exportDisassembly and rawBytecode then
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

                if run.exportIndividualSources and quality ~= "FAILED"
                    and type(sourceText) == "string" and sourceText ~= "" then
                    local sourceSuffix = quality == "SUCCESS" and ".luau" or ".partial.luau"
                    local header = ""
                    if quality ~= "SUCCESS" then
                        header = "-- Velox status: PARTIAL (unverified). " .. compactReportField(qualityReason, 200) .. "\n"
                    end
                    if item.uncertain then
                        header ..= "-- Velox status: ownership uncertain (no matching Starter* template).\n"
                    end
                    local saved, artifactPath = saveArtifact(artifactBase .. sourceSuffix,
                        header .. buildIndividualSourceArtifact(sourceText))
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
                        "%s\nIssue: %s\n\n%s",
                        sectionTitle(item.kind, item.path, "PARTIAL", coreDiagnostics.nativeBackendUsed,
                            coreDiagnostics.recoverySelected == "state-loop emission selected", item.uncertain),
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
                        "%s\n\n%s",
                        sectionTitle(item.kind, item.path, "VALIDATED", coreDiagnostics.nativeBackendUsed,
                            coreDiagnostics.recoverySelected == "state-loop emission selected", item.uncertain),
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
                uncertain = item.uncertain == true,
                artifactBase = artifactBase,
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
                backend = not duplicatePath and (coreDiagnostics.backend
                    or (coreDiagnostics.nativeBackendUsed and "executor-native-fallback" or "velox-bytecode")) or nil,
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
            if duplicatePath then
                -- Looked up by bytecode: sibling scripts can share one path.
                record.duplicateOf = duplicatePath
                record.duplicateRecord = recordsByBytecode[rawBytecode]
            elseif rawBytecode then
                recordsByBytecode[rawBytecode] = record
            end
            if record.recoveryAttempted then
                DecompilerState.recoveryAttempts += 1
                if record.recoverySelected == "state-loop emission selected" then
                    DecompilerState.recoveryAccepted += 1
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


        local scanCurrent, scanTotal = DecompilerState.current, DecompilerState.total
        local postScanRecoveryAttempts = 0
        local postScanRecoveryAccepted = 0
        local postScanRecoveryRejected = 0
        local postScanRecoverySkipped = 0
        local postScanRecoveryNotAttempted = 0
        if run.enablePostScanRecovery == true and not DecompilerState.stopRequested then
            local recoveryQueue = {}
            for _, record in ipairs(records) do
                if record.status == "PARTIAL" and record.backend == "velox-bytecode"
                    and record.sourceGenerated == true and record.instanceRef ~= nil
                    and type(record.rawBytecode) == "string" and record.rawBytecode ~= "" then
                    recoveryQueue[#recoveryQueue + 1] = record
                end
            end

            local maxRecoveryAttempts = math.max(0, math.floor(tonumber(run.postScanRecoveryMaxAttempts) or 24))
            local recoveryLimit = math.min(#recoveryQueue, maxRecoveryAttempts)
            local previousBackendMode = Config.nativeBackendMode
            local previousAlternateRecovery = Config.enableAlternateRecovery
            local previousYieldCallback = Config.cooperativeYieldFn
            Config.nativeBackendMode = "velox"
            Config.enableAlternateRecovery = true
            DecompilerState.postScanQueued = recoveryLimit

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
                DecompilerState.postScanAttempts = postScanRecoveryAttempts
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
                        "%s\n\n%s",
                        sectionTitle(record.kind or "Script", record.path or "<unknown>", "VALIDATED",
                            false, true, record.uncertain),
                        stripGeneratedSourceAnnotations(retrySource)
                    )
                    if run.exportIndividualSources and record.artifactBase then
                        local saved, artifactPath = saveArtifact(record.artifactBase .. ".recovered.luau",
                            "-- Velox status: VALIDATED (syntax only) after post-scan recovery.\n"
                                .. buildIndividualSourceArtifact(retrySource))
                        record.artifactPaths[#record.artifactPaths + 1] = (saved and "recovered-source="
                            or "recovered-source-export-error=") .. tostring(artifactPath)
                    end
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
                    record.postScanRecoverySelected = "accepted"
                    postScanRecoveryAccepted += 1
                    DecompilerState.postScanAccepted = postScanRecoveryAccepted
                else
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
                        "%s\nIssue: %s\n\n%s",
                        sectionTitle(record.kind or "Script", record.path or "<unknown>", "PARTIAL",
                            false, false, record.uncertain),
                        updatedIssue,
                        stripGeneratedSourceAnnotations(record.sourceText or "")
                    )
                    partialOutput[#partialOutput + 1] = record.sourceSection
                    postScanRecoveryRejected += 1
                    DecompilerState.postScanRejected = postScanRecoveryRejected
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
                postScanRecoveryNotAttempted = recoveryLimit - postScanRecoveryAttempts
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
        DecompilerState.current, DecompilerState.total = scanCurrent, scanTotal

        if DecompilerState.superseded then
            -- A newer instance owns the interface and the export files now.
            finishPerformanceTelemetry(performanceTelemetry)
            DecompilerState.running = false
            return
        end

        local cancelled = DecompilerState.stopRequested
        local performanceMetrics = finishPerformanceTelemetry(performanceTelemetry)
        workerArtifacts.performanceMetrics = performanceMetrics
        if performanceMetrics then
            local sampled = performanceMetrics.frameSamples > 0
            DecompilerState.telemetry = {
                fps = sampled and performanceMetrics.effectiveFps or nil,
                averageMs = sampled and performanceMetrics.averageFrameMs or nil,
                heapMb = performanceMetrics.luaHeapEndMb,
                totalMb = performanceMetrics.totalMemoryEndMb,
            }
        end
        local combinedSourcePath = nil
        if run.exportCombinedSource then
            local combinedSourceText = buildCombinedSourceText(output, partialOutput, remotePaths)
            workerArtifacts.combinedSourceText = combinedSourceText
            local sourceSaved, sourcePathOrError = saveArtifact(exportNames.sourceOutputFile, combinedSourceText)
            if sourceSaved then
                combinedSourcePath = sourcePathOrError
                workerArtifacts.combinedSourcePath = sourcePathOrError
                DecompilerState.sourceExportPath = sourcePathOrError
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
        local exportErrors = workerArtifacts.combinedSourceExportError and 1 or 0
        local unsupportedVersions = 0
        for _, record in ipairs(records) do
            for _, artifact in ipairs(record.artifactPaths or {}) do
                if artifact:find("-error=", 1, true) then exportErrors += 1 end
            end
            if record.status == "FAILED" and tostring(record.reason):find("unsupported bytecode version", 1, true) then
                unsupportedVersions += 1
            end
        end
        local overallStatus = cancelled and "Cancelled (partial results)"
            or ((DecompilerState.failures > 0 or DecompilerState.partials > 0 or exportErrors > 0)
                and "Completed with warnings" or "Completed")
        local report = {
            "VELOX HUB DECOMPILER V36",
            string.format("Run: %s %s | Executor: %s | Duration: %.2fs", generatedDate, generatedTime, executorLabel, elapsedSeconds),
            string.format("Status: %s | Backend mode: %s", overallStatus, tostring(run.backendMode)),
            string.format("Scripts: %d total | %d LocalScripts | %d ModuleScripts",
                DecompilerState.localScripts + DecompilerState.moduleScripts,
                DecompilerState.localScripts,
                DecompilerState.moduleScripts),
            string.format("Results: %d validated | %d partial | %d failed | %d duplicates skipped",
                DecompilerState.exported, DecompilerState.partials, DecompilerState.failures, DecompilerState.duplicates),
            string.format("Also: %d failed on an unsupported bytecode version | %d uncertain-ownership scripts included | %d export errors",
                unsupportedVersions, DecompilerState.uncertainIncluded, exportErrors),
            string.format("Partial breakdown: %d syntax failed | %d syntax passed with warnings | %d syntax unverified",
                partialSyntaxFailed, partialSyntaxPassed, partialSyntaxUnverified),
            string.format("In-decompile recovery: %d attempts | %d accepted | post-scan recovery: %s | %d attempts | %d accepted | %d rejected | %d skipped by limit | %d not attempted (stopped)",
                recoveryAttempts,
                recoverySelections,
                run.enablePostScanRecovery and "ON" or "OFF",
                postScanRecoveryAttempts,
                postScanRecoveryAccepted,
                postScanRecoveryRejected,
                postScanRecoverySkipped,
                postScanRecoveryNotAttempted),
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
            (run.exportCombinedSource or run.exportIndividualSources)
                and "Source output is exported separately unless source embedding is enabled."
                or "Source export is disabled; enable combined or individual source export to save reconstructed code.",
            string.format("Exports: combined source %s | individual source %s | embed source in report %s | raw bytecode %s | disassembly %s",
                run.exportCombinedSource and "ON" or "OFF",
                run.exportIndividualSources and "ON" or "OFF",
                run.includeSourceInReport and "ON" or "OFF",
                run.exportRawBytecode and "ON" or "OFF",
                run.exportDisassembly and "ON" or "OFF"),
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
                tostring(record.backend or "not run"),
                tonumber(record.bytecodeBytes) or 0)
            if issue and issue ~= "" then
                summary = summary .. " | " .. compactReportField(issue, 240)
            elseif record.nativeFallbackReason then
                summary = summary .. " | native fallback: " .. compactReportField(record.nativeFallbackReason, 180)
            end
            if record.uncertain then
                summary = summary .. " | ownership uncertain"
            end
            for _, artifact in ipairs(record.artifactPaths or {}) do
                if artifact:find("-error=", 1, true) then
                    summary = summary .. " | export error: " .. compactReportField(artifact, 160)
                end
            end
            if record.recoveryAttempted then
                summary = summary .. " | in-decompile recovery: " .. compactReportField(record.recoverySelected or "attempted", 120)
            end
            if record.postScanRecoveryAttempted then
                summary = summary .. " | post-scan recovery: " .. compactReportField(record.postScanRecoverySelected or "attempted", 120)
            end
            report[#report + 1] = summary
        end

        if run.includeSourceInReport and #output > 0 then
            report[#report + 1] = ""
            report[#report + 1] = "VALIDATED SOURCE (SYNTAX ONLY)"
            for _, section in ipairs(output) do
                report[#report + 1] = section
            end
        end

        if run.includeSourceInReport and #partialOutput > 0 then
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

        if run.includePrototypeInspector and #prototypeSections > 0 then
            report[#report + 1] = ""
            report[#report + 1] = "PROTOTYPE INSPECTOR"
            for _, section in ipairs(prototypeSections) do
                report[#report + 1] = section
            end
        end

        if run.includeVerboseDiagnostics then
            if #disassemblyDiagnostics > 0 then
                report[#report + 1] = ""
                report[#report + 1] = "VERBOSE BYTECODE DIAGNOSTICS"
                for _, section in ipairs(disassemblyDiagnostics) do
                    report[#report + 1] = section
                end
            end
            if run.includeExcludedPaths and #excludedDetails > 0 then
                report[#report + 1] = ""
                report[#report + 1] = "EXCLUDED SCRIPT PATHS"
                for _, detail in ipairs(excludedDetails) do
                    report[#report + 1] = detail
                end
            end
        end

        local finalText = table.concat(report, "\n")
        -- The inspector reads sourceText; the formatted copies are no longer needed.
        for _, record in ipairs(records) do
            record.sourceSection = nil
        end

        DecompilerState.lastOutput = finalText
        workerArtifacts.finalText = finalText
        updateDecompilerGui(
            "Saving",
            DecompilerState.current,
            DecompilerState.total,
            "Saving " .. exportNames.outputFile .. "...",
            "SCANNING"
        )

        local saveOk, saveError = pcall(writefile, exportNames.outputFile, finalText)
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
                exportNames.outputFile,
                #finalText,
                elapsedSeconds,
                DecompilerState.exported,
                DecompilerState.partials,
                DecompilerState.failures,
                combinedSourcePath or (run.exportCombinedSource and "export failed" or "disabled")
            ),
            cancelled and "CANCELLED" or "COMPLETE"
        )

        print(string.format(
            "[Velox Hub Decompiler V36] %s in %.2fs | executor: %s | validated: %d | partial: %d | duplicates: %d | failures: %d | excluded system/non-game/uncertain: %d/%d/%d | file: %s",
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
            exportNames.outputFile
        ))
        end, function(err)
            local message = tostring(err)
            if type(debug) == "table" and type(debug.traceback) == "function" then
                return debug.traceback(message, 2)
            end
            return message
        end)

        restoreIdleConfig()
        if not workerOk then
            DecompilerState.running = false
            if workerArtifacts.performanceTelemetry then
                pcall(finishPerformanceTelemetry, workerArtifacts.performanceTelemetry)
            end
            local message = tostring(workerError)
            if not workerArtifacts.saved and not DecompilerState.superseded and type(writefile) == "function" then
                local emergencyText = workerArtifacts.finalText
                if type(emergencyText) ~= "string" or emergencyText == "" then
                    local emergency = {
                        "-- Velox Hub Decompiler V36",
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
                local emergencySaveOk, emergencySaveError = pcall(writefile, exportNames.outputFile, emergencyText)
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

do
    local previousShutdown = DecompilerEnvironment.__VELOX_HUB_SHUTDOWN
    if type(previousShutdown) == "function" then
        pcall(previousShutdown)
    end
    DecompilerEnvironment.__VELOX_HUB_SHUTDOWN = function()
        DecompilerState.superseded = true
        DecompilerState.stopRequested = true
        disconnectDecompilerUi()
        if DecompilerUI.gui then
            pcall(function() DecompilerUI.gui:Destroy() end)
            DecompilerUI.gui = nil
        end
    end
end

local guiOk, guiError = pcall(buildDecompilerGui)
if not guiOk then
    warn("[Velox Decompiler] GUI creation failed: " .. tostring(guiError))
else
    updateDecompilerGui(
        "Ready",
        0,
        0,
        "Ready. A scan covers game LocalScripts and ModuleScripts and lists client-visible remotes.",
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
