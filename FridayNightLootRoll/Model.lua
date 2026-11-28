local _, A = ...
local M = {}
A.Model = M

function M.safe(value, expected)
    if issecretvalue and issecretvalue(value) then return nil end
    if type(value) == expected then return value end
end
local safe = M.safe

local function clean(s)
    return (s:gsub("|H[^|]+|h(.-)|h", "%1"):gsub("|cn[%w_]+:", "")
        :gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):match("^%s*(.-)%s*$"))
end

local function short(s)
    return (s:gsub("%-([^%s%-]+)$", "")):lower()
end

function M.new(selfName)
    local model = { drops = {}, byID = {}, selfName = selfName or "You", groupEpoch = 0, archived = {}, priorWins = {} }
    return setmetatable(model, { __index = M })
end

function M:drop(id, item)
    local d = self.byID[id]
    if d then return d end
    if self.archived[id] then return end
    d = { id = id, item = item, title = item:match("|h%[(.-)%]|h") or "Unknown item",
          players = {}, nextOrder = 0, epoch = self.groupEpoch }
    self.byID[id] = d
    self.drops[#self.drops + 1] = d
    if #self.drops > 200 then
        local old = table.remove(self.drops, 1)
        if self.byID[old.id] == old then self.byID[old.id] = nil end
        self.archived[old.id] = true
        if old.winner and old.epoch == self.groupEpoch then
            self.priorWins[#self.priorWins + 1] = old.winner
        end
    end
    return d
end

function M:person(d, name, guid, isSelf)
    name = clean(name)
    if name == "You" or isSelf then name = self.selfName end
    if name == "" then return end
    local alias, conflicts = nil, 0
    for _, p in ipairs(d.players) do
        if guid and p.guid == guid then return p end
        if (not guid or not p.guid or p.guid == guid) then
            if name:lower() == p.name:lower() then
                if guid then p.guid = guid end
                return p
            end
            -- Allow a unique realm-qualified alias; don't collapse differing qualified names.
            local hasRealm = name:find("-", 1, true)
            local pHasRealm = p.name:find("-", 1, true)
            if short(name) == short(p.name) and (not hasRealm or not pHasRealm) then
                alias = p
                conflicts = conflicts + 1
            end
        end
    end
    if conflicts == 1 then
        if name:find("-", 1, true) then alias.name = name end
        if guid then alias.guid = guid end
        return alias
    end
    local p = { name = name, guid = guid }
    d.players[#d.players + 1] = p
    return p
end

local labels = { Need = true, Greed = true, Pass = true, Disenchant = true }
function M:chat(line)
    line = safe(line, "string")
    if not line then return end
    -- Forever's chat history token is the same per-drop identifier reported by loot-history.
    -- Deliberately don't guess a drop by item name if an untagged message could concern two copies.
    local id, body = line:match("|HlootHistory:(%d+)|h.-|h:%s*(.+)")
    if not id then return end
    local first, last, item = body:find("(|cn[%w_]+:|Hitem:[^|]+|h.-|h)")
    if not first then
        first, last, item = body:find("(|Hitem:[^|]+|h.-|h)")
    end
    if not first then return end
    -- Surrounding color tokens aren't part of the player's name.
    local before = clean(body:sub(1, first - 1))
    local after = clean(body:sub(last + 1))
    local d = self:drop(tonumber(id), item)
    if not d then return end
    if before:match("^Everyone passed") or after:match("^Everyone passed") then
        if not d.winner then d.done, d.allPassed = true, true end
        return d
    end
    local name, choice = before:match("^(.+) has selected (%a+) for:$")
    if not name then name, choice = before:match("^(You) have selected (%a+) for:$") end
    if not name then
        name = before:match("^(.+) passed on:$")
        if name then choice = "Pass" end
    end
    if name and labels[choice] then
        local p = self:person(d, name)
        if p then
            if not p.order then d.nextOrder = d.nextOrder + 1; p.order = d.nextOrder end
            if not p.nativeChoice then p.choice = choice end
        end
    else
        local kind, score = before:match("^(%a+) Roll%s*%-%s*(%d+) for$")
        name = after:match("^by (.+)$")
        if kind and labels[kind] and name then
            local p = self:person(d, name)
            if p then
                if not p.nativeChoice then p.choice = kind end
                p.roll = p.roll or tonumber(score)
            end
        else
            name = before:match("^(.+) won:$") or after:match("^Won by:?%s+(.+)$")
            if name then
                local p = self:person(d, name)
                if not d.nativeWinner then d.winner = p end
                if p then d.done = true end
            end
        end
    end
    return d
end

local function nativeChoice(n)
    n = safe(n, "number")
    if n == nil then return nil end
    local e = Enum and Enum.EncounterLootDropRollState or {}
    if n == (e.NeedMainSpec or 0) or n == (e.NeedOffSpec or 1) then return "Need" end
    if n == (e.Disenchant or 2) then return "Disenchant" end
    if n == (e.Greed or 3) then return "Greed" end
    if n == (e.Pass or 5) then return "Pass" end
    return nil -- no-roll/unavailable is not a pass
end

function M:native(encounter, dropID, raw, allowNew)
    raw = safe(raw, "table")
    dropID = safe(dropID, "number") or (raw and safe(raw.lootListID, "number"))
    if not raw or not dropID then return end
    local d = self.byID[dropID]
    if not d then
        local item = safe(raw.itemHyperlink, "string")
        if not item or not allowNew then return end
        d = self:drop(dropID, item)
        if not d then return end
    end
    d.encounter = encounter or d.encounter
    local rows = safe(raw.rollInfos, "table")
    if rows then
        for i = 1, 40 do
            local row = safe(rows[i], "table")
            if not row then break end
            local name = safe(row.playerName, "string")
            local me = safe(row.isSelf, "boolean")
            local guid = safe(row.playerGUID, "string") or safe(row.playerGuid, "string")
            local p = self:person(d, name or (me and self.selfName) or "", guid, me)
            if p then
                local choice = nativeChoice(row.state)
                if choice then p.choice, p.nativeChoice = choice, true end
                local roll = safe(row.roll, "number")
                if roll and roll > 0 then p.roll = roll end
                if safe(row.isWinner, "boolean") then
                    d.winner, d.done, d.nativeWinner, d.allPassed = p, true, true, nil
                end
            end
        end
        d.eligibleCount = math.max(d.eligibleCount or 0, #rows)
    end
    local row = safe(raw.winner, "table")
    if row then
        local name = safe(row.playerName, "string")
        if name then
            local p = self:person(d, name, safe(row.playerGUID, "string") or safe(row.playerGuid, "string"), safe(row.isSelf, "boolean"))
            if p then
                local roll = safe(row.roll, "number")
                if roll and roll > 0 then p.roll = roll end
                d.winner, d.done, d.nativeWinner, d.allPassed = p, true, true, nil
            end
        end
    end
    if safe(raw.allPassed, "boolean") and not d.winner then d.done, d.allPassed = true, true end
    return d
end

function M.ordered(d)
    local out = {}
    for i, p in ipairs(d.players) do out[i] = p end
    table.sort(out, function(l, r)
        return (l.order or math.huge) < (r.order or math.huge) or
            ((l.order or math.huge) == (r.order or math.huge) and l.name < r.name)
    end)
    return out
end

function M.lateNeed(d)
    if not d.winner or d.winner.choice ~= "Need" or not d.eligibleCount
        or d.eligibleCount < 2 or d.nextOrder ~= d.eligibleCount or #d.players ~= d.eligibleCount
        or d.winner.order ~= d.eligibleCount then return false end
    for _, p in ipairs(d.players) do
        if p ~= d.winner and (not p.order or p.choice ~= "Greed") then return false end
    end
    return true
end

function M:reset()
    -- Old native snapshots/late chat for known drops cannot resurrect cleared history.
    for id in pairs(self.byID) do self.archived[id] = true end
    self.byID, self.drops, self.priorWins = {}, {}, {}
end

function M:tally()
    local byName, rows = {}, {}
    local function count(w)
        if w then
            local k = w.guid or w.name:lower()
            local row = byName[k]
            if not row then
                row = { name = w.name, total = 0, Need = 0, Greed = 0 }
                byName[k] = row
                rows[#rows + 1] = row
            end
            row.total = row.total + 1
            if w.choice == "Need" or w.choice == "Greed" then row[w.choice] = row[w.choice] + 1 end
        end
    end
    for _, w in ipairs(self.priorWins) do count(w) end
    for _, d in ipairs(self.drops) do
        if d.epoch == self.groupEpoch then count(d.winner) end
    end
    table.sort(rows, function(l, r) return l.total > r.total or (l.total == r.total and l.name < r.name) end)
    return rows
end
