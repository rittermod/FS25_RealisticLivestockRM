--[[
    RLGestation - the one home of a pregnancy's calendar logic: when birth is due, how far along
    a pregnancy is, and the due date a conception sets.

    Dates are calendar dates as RLCalendar.getDate returns them (January and February carry the
    next calendar year). Pure: plain data in and out, no g_* read, no random draw, no setting.
    RLConstants.DAYS_PER_MONTH is read at call time only.
]]

local Log = RmLogging.getLogger("RLRM")

RLGestation = {}


--- A calendar position in months: whole months plus the share of the month already passed.
--- @param day number day of the month
--- @param month number calendar month, 1..12
--- @param year number calendar year
--- @return number position months since year 0, month 1, day 1
local function position(day, month, year)
    return year * 12 + (month - 1) + (day - 1) / RLConstants.DAYS_PER_MONTH[month]
end


--- Whether a pregnancy is due on this game day.
--- In the due month birth is due once the day reaches the due day, or on the period's last day.
--- @param expected table due date { day, month, year }
--- @param day number today's calendar day
--- @param month number today's calendar month
--- @param year number today's calendar year
--- @param currentDayInPeriod number today's day within the period
--- @param daysPerPeriod number days per period
--- @return boolean due true when birth is due today
--- @return string reason later-month | earlier-month | on-or-after-day | last-day | before-day
function RLGestation.isDue(expected, day, month, year, currentDayInPeriod, daysPerPeriod)
    local today = year * 12 + (month - 1)
    local dueMonth = expected.year * 12 + (expected.month - 1)

    if today > dueMonth then
        Log:trace("RLGestation.isDue: %s/%s/%s past due month %s/%s -> due (later-month)",
            tostring(day), tostring(month), tostring(year), tostring(expected.month), tostring(expected.year))
        return true, "later-month"
    end

    if today < dueMonth then
        Log:trace("RLGestation.isDue: %s/%s/%s before due month %s/%s -> not due (earlier-month)",
            tostring(day), tostring(month), tostring(year), tostring(expected.month), tostring(expected.year))
        return false, "earlier-month"
    end

    if day >= expected.day then
        Log:trace("RLGestation.isDue: day %s reaches due day %s -> due (on-or-after-day)",
            tostring(day), tostring(expected.day))
        return true, "on-or-after-day"
    end

    if currentDayInPeriod >= daysPerPeriod then
        Log:trace("RLGestation.isDue: day %s before due day %s on the period's last day %s/%s -> due (last-day)",
            tostring(day), tostring(expected.day), tostring(currentDayInPeriod), tostring(daysPerPeriod))
        return true, "last-day"
    end

    Log:trace("RLGestation.isDue: day %s before due day %s, period day %s/%s -> not due (before-day)",
        tostring(day), tostring(expected.day), tostring(currentDayInPeriod), tostring(daysPerPeriod))
    return false, "before-day"
end


--- The share of the pregnancy passed by today, from its due date and length, as 0-100.
--- @param pregnancy table { duration, expected = { day, month, year } }
--- @param day number today's calendar day
--- @param month number today's calendar month
--- @param year number today's calendar year
--- @return number progress 0-100, clamped; 100 for a non-positive duration
function RLGestation.getProgress(pregnancy, day, month, year)
    local duration = pregnancy.duration

    if not (duration > 0) then
        Log:trace("RLGestation.getProgress: duration %s is not positive -> 100", tostring(duration))
        return 100
    end

    local expected = pregnancy.expected
    local due = position(expected.day, expected.month, expected.year)
    local share = (position(day, month, year) - (due - duration)) / duration

    if share <= 0 then
        Log:trace("RLGestation.getProgress: %s/%s/%s at or before the start (due %s/%s/%s, %s months) -> 0",
            tostring(day), tostring(month), tostring(year), tostring(expected.day), tostring(expected.month),
            tostring(expected.year), tostring(duration))
        return 0
    end

    if share >= 1 then
        Log:trace("RLGestation.getProgress: %s/%s/%s on or past due %s/%s/%s -> 100",
            tostring(day), tostring(month), tostring(year), tostring(expected.day), tostring(expected.month),
            tostring(expected.year))
        return 100
    end

    Log:trace("RLGestation.getProgress: %s/%s/%s due %s/%s/%s, %s months -> %.4f",
        tostring(day), tostring(month), tostring(year), tostring(expected.day), tostring(expected.month),
        tostring(expected.year), tostring(duration), share * 100)
    return share * 100
end


--- The due date of a pregnancy conceived on a day: the same day, duration months on.
--- The day is clamped to the due month's length.
--- @param day number conception day of the month
--- @param month number conception calendar month
--- @param year number conception calendar year
--- @param duration number pregnancy length in months
--- @return number dueDay
--- @return number dueMonth
--- @return number dueYear
function RLGestation.getDueDate(day, month, year, duration)
    local total = year * 12 + (month - 1) + duration
    local dueYear = math.floor(total / 12)
    local dueMonth = total % 12 + 1
    local monthLength = RLConstants.DAYS_PER_MONTH[dueMonth]
    local dueDay = day

    if day > monthLength then
        dueDay = monthLength
        Log:trace("RLGestation.getDueDate: day %s clamped to %s in month %s", tostring(day), tostring(monthLength),
            tostring(dueMonth))
    end

    Log:trace("RLGestation.getDueDate: %s/%s/%s + %s months -> %s/%s/%s", tostring(day), tostring(month),
        tostring(year), tostring(duration), tostring(dueDay), tostring(dueMonth), tostring(dueYear))

    return dueDay, dueMonth, dueYear
end


--- The months the "due soon" count covers: the current calendar month and the next one.
RLGestation.DUE_WINDOW_MONTHS = 2


--- The young carried by pregnancies whose birth falls in the next months, counted from the litters
--- already stored at conception (the same number AnimalReproduction.reproduce reads as childNum).
--- A pregnancy counts when its due month is on or before the last month of the window; an overdue one
--- counts too, as isDue treats it as due. Pure: no g_* read.
--- @param animals table|nil list of animals; each may carry isPregnant and pregnancy { expected, pregnancies }
--- @param month number today's calendar month, 1..12
--- @param year number today's calendar year
--- @param horizon number|nil months covered, the current one included; defaults to DUE_WINDOW_MONTHS
--- @return number young litter members due inside the window, 0 when none
function RLGestation.countDueYoung(animals, month, year, horizon)
    if animals == nil then return 0 end

    local last = year * 12 + (month - 1) + (horizon or RLGestation.DUE_WINDOW_MONTHS) - 1
    local total = 0

    for _, animal in pairs(animals) do
        local pregnancy = animal.pregnancy
        if animal.isPregnant == true and pregnancy ~= nil and pregnancy.expected ~= nil
            and type(pregnancy.pregnancies) == "table"
            and type(pregnancy.expected.year) == "number" and type(pregnancy.expected.month) == "number"
            and pregnancy.expected.year * 12 + (pregnancy.expected.month - 1) <= last
        then
            total = total + #pregnancy.pregnancies
        end
    end

    Log:trace("RLGestation.countDueYoung: %s/%s window ends index %s -> %d young", tostring(month), tostring(year),
        tostring(last), total)
    return total
end

Log:debug("RLGestation: loaded")
