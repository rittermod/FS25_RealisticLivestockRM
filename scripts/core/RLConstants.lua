-- RLConstants.lua
-- Shared constants used across the mod (area codes, days per month, marks,
-- etc.). Extracted from RealisticLivestock.lua to break reverse dependency.

RLConstants = {}

local Log = RmLogging.getLogger("RLRM")


RLConstants.MARKS = {
    ["AI_MANAGER_SELL"] = {
        ["key"] = "AI_MANAGER_SELL",
        ["active"] = false,
        ["priority"] = 3,
        ["text"] = "aiManager_sell"
    },
    ["AI_MANAGER_CASTRATE"] = {
        ["key"] = "AI_MANAGER_CASTRATE",
        ["active"] = false,
        ["priority"] = 5,
        ["text"] = "aiManager_castrate"
    },
    ["AI_MANAGER_DISEASE"] = {
        ["key"] = "AI_MANAGER_DISEASE",
        ["active"] = false,
        ["priority"] = 2,
        ["text"] = "aiManager_disease"
    },
    ["AI_MANAGER_INSEMINATE"] = {
        ["key"] = "AI_MANAGER_INSEMINATE",
        ["active"] = false,
        ["priority"] = 4,
        ["text"] = "aiManager_ai"
    },
    ["AI_MANAGER_MOVE"] = {
        ["key"] = "AI_MANAGER_MOVE",
        ["active"] = false,
        ["priority"] = 6,
        ["text"] = "aiManager_move"
    },
    ["PLAYER"] = {
        ["key"] = "PLAYER",
        ["active"] = false,
        ["priority"] = 1,
        ["text"] = "player"
    }
}


RLConstants.MAP_TO_AREA_CODE = {
    ["Riverbend Springs"] = 2,
    ["Hutan Pantai"] = 3,
    ["Zielonka"] = 5,
    ["Zacieczki"] = 5,
    ["Szpakowo"] = 5,
    ["Pallegney"] = 4,
    ["Oberschwaben"] = 6,
    ["Starowies"] = 5,
    ["Lipinki"] = 5,
    ["Rhönplateu"] = 6,
    ["Schwesing Bahnhof"] = 6,
    ["Riverview"] = 1,
    ["Sobolewo"] = 5,
    ["Tässi Farm"] = 8,
    ["HORSCH AgroVation"] = 10,
    ["New Bartelshagenn"] = 6,
    ["HermannsHausen"] = 5,
    ["Oak Bridge Farm"] = 1,
    ["Calmsden Farm"] = 1,
    ["Frankenmuth Farming Map"] = 2,
    ["North Frisian 25"] = 6,
    ["Alma, Missouri"] = 2,
    ["Michigan Map"] = 2
}

RLConstants.AREA_CODES = {
    [1] = {
        ["code"] = "UK",
        ["country"] = "United Kingdom"
    },
    [2] = {
        ["code"] = "US",
        ["country"] = "United States"
    },
    [3] = {
        ["code"] = "CH",
        ["country"] = "China"
    },
    [4] = {
        ["code"] = "FR",
        ["country"] = "France"
    },
    [5] = {
        ["code"] = "PL",
        ["country"] = "Poland"
    },
    [6] = {
        ["code"] = "DE",
        ["country"] = "Germany"
    },
    [7] = {
        ["code"] = "CA",
        ["country"] = "Canada"
    },
    [8] = {
        ["code"] = "EE",
        ["country"] = "Estonia"
    },
    [9] = {
        ["code"] = "IT",
        ["country"] = "Italy"
    },
    [10] = {
        ["code"] = "CZ",
        ["country"] = "Czech Republic"
    },
    [11] = {
        ["code"] = "RU",
        ["country"] = "Russia"
    },
    [12] = {
        ["code"] = "SW",
        ["country"] = "Sweden"
    },
    [13] = {
        ["code"] = "NO",
        ["country"] = "Norway"
    },
    [14] = {
        ["code"] = "FI",
        ["country"] = "Finland"
    },
    [15] = {
        ["code"] = "JP",
        ["country"] = "Japan"
    },
    [16] = {
        ["code"] = "SP",
        ["country"] = "Spain"
    }
}


-- Reverse lookup: RL area-code string ("DE") -> AREA_CODES index. Built once
-- from AREA_CODES so the two tables can never drift.
RLConstants.AREA_CODES_BY_CODE = {}

for index, entry in ipairs(RLConstants.AREA_CODES) do
    RLConstants.AREA_CODES_BY_CODE[entry.code] = index
end


RLConstants.DAYS_PER_MONTH = {
    [1] = 31,
    [2] = 28,
    [3] = 31,
    [4] = 30,
    [5] = 31,
    [6] = 30,
    [7] = 31,
    [8] = 31,
    [9] = 30,
    [10] = 31,
    [11] = 30,
    [12] = 31
}


RLConstants.START_YEAR = {
    ["FULL"] = 2024,
    ["PARTIAL"] = 24
}


-- AI insemination straw-purchase quantity ladder. A CONTIGUOUS 1..22 array:
-- consumers both iterate it with pairs() (to build stepper labels) and index it
-- positionally by stepper state ([state]), so the order and the gap-free 1..22
-- keys are load-bearing - keep it a plain sequence, never a sparse map.
RLConstants.DEWAR_QUANTITIES = {
    1,
    2,
    3,
    4,
    5,
    10,
    15,
    20,
    25,
    30,
    40,
    50,
    75,
    100,
    150,
    200,
    250,
    300,
    400,
    500,
    750,
    1000
}


-- Genetics domain bounds. Every genetics trait value the mod generates, stores
-- or transports lives in [GENETICS_MIN, GENETICS_MAX]. This is the intended one
-- home for the domain: RLGeneticsDraw reads these rather than carrying its own
-- copies, and new consumers are expected to do the same. Retrofitting the
-- literals that predate this constant is tracked separately and NOT done yet,
-- so hardcoded 0.25 / 1.75 / 1.5 still survive across the tree. GENETICS_SPAN is
-- DERIVED, never a literal, so it cannot drift from the bounds it summarises.
RLConstants.GENETICS_MIN = 0.25
RLConstants.GENETICS_MAX = 1.75
RLConstants.GENETICS_SPAN = RLConstants.GENETICS_MAX - RLConstants.GENETICS_MIN


-- Maximum lifespan in months per animal type, keyed by the UPPERCASE type NAME.
-- The index is registration order and shifts with load order, so a name is the
-- only stable key; the caller resolves the name and passes it.
--
-- The same numbers already appear in the old-age death mechanic, in two places:
-- AnimalHealth.getOldAgeRange and
-- RealisticLivestock.calculateOldAgeMonthlyAnimalDeaths. This table is a THIRD
-- copy and nothing compares the three - both of those hold their numbers inline
-- in an if/elseif chain, and a test reads only the getter's resulting chance -
-- so a change here has to be made in all three by hand.
--
-- A type absent from this table has no entry rather than a default, matching
-- what the two authorities do with an unrecognised type: they leave it at a
-- minAge of 20000 and it never dies of old age.
--
-- READ-ONLY by contract. Consumers share this object rather than a copy, so a
-- mutation reaches all of them; there is deliberately no defensive copy and no
-- metatable freeze.
RLConstants.MAX_LIFESPAN_MONTHS_BY_TYPE = {
    COW = 240,
    PIG = 240,
    SHEEP = 144,
    HORSE = 360,
    CHICKEN = 96,
    ALPACA = 240
}


-- Health lost per hour by an unfed animal whose subtype XML sets no health#decreasePerHour.
RLConstants.HEALTH_DECREASE_PER_HOUR = 8

-- Share of the animal's normal weight for its age at which starvation stops taking weight.
RLConstants.STARVATION_WEIGHT_FLOOR_FACTOR = 0.5


-- Severity vocabulary. Definition-only data on the message rows: never saved, never streamed,
-- so changing a message's severity is not a savegame or wire change. The Diseases dialog
-- derives a row's severity from its row group (RLDiseaseStatus.rowSeverity).
RLConstants.SEVERITY = {
    INFO = "info",
    SUCCESS = "success",
    NOTICE = "notice",
    WARNING = "warning"
}


-- Prefixes of the trailing args the herdsman puts on its messages (the task's name, the wage it cost).
-- They ride as ordinary string args after the positional ones, so they are saved and streamed as
-- before; RLMessageService.formatMessage finds them by prefix, so a translation with a different
-- number of %s tokens cannot misplace them, and an older message without them renders unchanged.
RLConstants.MESSAGE_EXTRA = {
    TASK = "@task=",
    WAGE = "@wage="
}


-- Icon style per severity VALUE. Info has no entry, so its icon stays hidden. Colours are
-- keyed by the game's colour-blind setting ([false] normal, [true] colour-blind). `shape` names
-- the glyph, so a surface with its own row height can map it to a profile of its own size.
-- A style may carry `selectedColor`, keyed the same way, for a selected row; without it the
-- selected row uses `color`.
RLConstants.SEVERITY_STYLE = {
    success = {
        shape = "circle",
        profile = "rlMenu_severityCircle",
        color = {
            [false] = { 0.33716, 0.55834, 0.0003, 1 },  -- fs25_colorGreen preset
            [true] = { 0.0742, 0.4341, 0.6939, 1 }      -- colorBlue preset
        },
        selectedColor = {
            [false] = { 0.015, 0.017, 0.015, 1 },       -- bitmap match for fs25_colorMainDark text, no preset
            [true] = { 0.015, 0.017, 0.015, 1 }         -- same in colour-blind mode
        }
    },
    notice = {
        shape = "triangle",
        profile = "rlMenu_severityTriangle",
        color = {
            [false] = { 0.8, 0.4, 0, 1 },               -- colorOrange preset
            [true] = { 0.53328, 0.06301, 0.00335, 1 }   -- fs25_colorOrangeDark preset
        }
    },
    warning = {
        shape = "triangle",
        profile = "rlMenu_severityTriangle",
        color = {
            [false] = { 0.8069, 0.0097, 0.0097, 1 },    -- colorRed preset
            [true] = { 1, 0.8632, 0.0232, 1 }           -- colour-blind yellow, no preset
        }
    }
}

-- Genetics tier colours, keyed by RLGeneticsFormatter colour key, then by the colour-blind setting.
-- The low tiers share the warning and notice colours; high to extremelyHigh run green to blue in both modes.
RLConstants.GENETICS_COLOR = {
    infertile = RLConstants.SEVERITY_STYLE.warning.color,
    extremelyLow = RLConstants.SEVERITY_STYLE.warning.color,
    veryLow = RLConstants.SEVERITY_STYLE.warning.color,
    low = RLConstants.SEVERITY_STYLE.notice.color,
    average = {
        [false] = { 1, 1, 1, 1 },
        [true] = { 1, 1, 1, 1 }
    },
    high = {
        [false] = { 0.1171, 0.4820, 0.0932, 1 },
        [true] = { 0.1171, 0.4820, 0.0932, 1 }
    },
    veryHigh = {
        [false] = { 0, 0.4981, 0.4431, 1 },
        [true] = { 0, 0.4981, 0.4431, 1 }
    },
    extremelyHigh = {
        [false] = { 0.0742, 0.4341, 0.6939, 1 },        -- colorBlue preset
        [true] = { 0.0742, 0.4341, 0.6939, 1 }
    }
}

-- Details pane value levels by rule name. Below `warningBelow` reads warning, below `noticeBelow` notice, and at or
-- above `noticeFrom` notice. Health and the care rows compare the whole percent the row shows; weight compares the
-- animal's weight as a share of its normal weight for its age.
RLConstants.PANE_LEVEL_THRESHOLDS = {
    health = { warningBelow = 50, noticeBelow = 80 },
    weight = { warningBelow = 0.60, noticeBelow = 0.85 },
    cleanliness = { noticeBelow = 50 },
    happiness = { noticeBelow = 50 },
    fitness = { noticeBelow = 50 },
    fleece = { noticeFrom = 100 }
}


Log:info("RLConstants loaded")
