local _, A = ...
local M, safe = A.Model, A.Model.safe
local m, db, chosen, demo, group, diag
local preview, previewSeq
local function tick(key)
    if diag then
        diag[key]=(diag[key] or 0)+1
        diag.lastEvent=key
        if type(time)=="function" then diag.lastAt=time() end
    end
end
local mode, inCombat, byCode = nil, false, false

local refresh, sync, showHistory, showSettings, showDetail, resetStarts
local PENDING_SECONDS, ROW_HEIGHT, HOLD_SECONDS = 100, 24, 5
local event = CreateFrame("Frame")
local panel = CreateFrame("Frame", "FridayNightLootRollWindow", UIParent, "BackdropTemplate")
panel:SetSize(520, 324)
panel:SetPoint("CENTER")
panel:SetClampedToScreen(true)
panel:SetMovable(true)
panel:EnableMouse(true)
panel:SetFrameStrata("DIALOG")
panel:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    edgeSize = 13, insets = {left=3,right=3,top=3,bottom=3} })
panel:SetBackdropColor(.036,.043,.060,.98)
panel:SetBackdropBorderColor(.46,.49,.57,1)
panel:Hide()
if UISpecialFrames then table.insert(UISpecialFrames,"FridayNightLootRollWindow") end

local function label(parent, style, anchor, x, y, width, justify)
    local f = parent:CreateFontString(nil, "OVERLAY", style)
    f:SetPoint(anchor, x, y)
    f:SetJustifyH(justify or "LEFT")
    if width then f:SetWidth(width); f:SetWordWrap(false) end
    return f
end
local title = label(panel,"GameFontNormalLarge","TOPLEFT",17,-14,304)
local drag = CreateFrame("Frame",nil,panel)
drag:SetPoint("TOPLEFT",8,-5)
drag:SetSize(315,30)
drag:EnableMouse(true)
drag:RegisterForDrag("LeftButton")
drag:SetScript("OnDragStart",function() panel:StartMoving() end)
drag:SetScript("OnDragStop",function() panel:StopMovingOrSizing() end)
local settings = CreateFrame("Frame","FridayNightLootRollSettings",UIParent,"BackdropTemplate")
settings:SetSize(320,138)
settings:SetPoint("CENTER",0,150)
settings:SetFrameStrata("DIALOG")
settings:SetClampedToScreen(true)
settings:EnableMouse(true)
settings:SetBackdrop({ bgFile="Interface\\Buttons\\WHITE8X8", edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",
    edgeSize=13,insets={left=3,right=3,top=3,bottom=3} })
settings:SetBackdropColor(.036,.043,.060,.99)
settings:SetBackdropBorderColor(.46,.49,.57,1)
settings:Hide()
if UISpecialFrames then table.insert(UISpecialFrames,"FridayNightLootRollSettings") end
local settingsTitle=label(settings,"GameFontNormalLarge","TOPLEFT",16,-15,255)
settingsTitle:SetText("Loot Roll Settings")
local settingsClose=CreateFrame("Button",nil,settings,"UIPanelCloseButton")
settingsClose:SetPoint("TOPRIGHT",-3,-3)
local check = CreateFrame("CheckButton","FridayNightLootRollCombatCheck",settings,"UICheckButtonTemplate")
check:SetSize(23,23)
check:SetPoint("TOPLEFT",15,-45)
local checkText = label(settings,"GameFontHighlight","TOPLEFT",45,-50,246)
checkText:SetText("Hide in Combat")
local help = label(settings,"GameFontHighlightSmall","TOPLEFT",17,-82,281)
help:SetWordWrap(true)
help:SetText("The live roll window stays hidden during combat. Roll tracking and History still work.")
check:SetScript("OnClick",function(self)
    if db then db.hideInCombat = not not self:GetChecked(); sync() end
end)
showSettings = function()
    if not db then return end
    if settings:IsShown() then settings:Hide(); return end
    check:SetChecked(db.hideInCombat)
    settings:Show()
end
local gear = CreateFrame("Button",nil,panel,"UIPanelButtonTemplate")
gear:SetSize(72,23)
gear:SetPoint("TOPRIGHT",-39,-9)
gear:SetText("Settings")
gear:SetScript("OnClick",showSettings)
local close = CreateFrame("Button",nil,panel,"UIPanelCloseButton")
close:SetPoint("TOPRIGHT",-3,-3)

local icon = panel:CreateTexture(nil,"ARTWORK")
icon:SetPoint("TOPLEFT",17,-48)
icon:SetSize(35,35)
local item = label(panel,"GameFontNormalLarge","TOPLEFT",61,-48,433)
local outcome = label(panel,"GameFontHighlightSmall","TOPLEFT",61,-72,433)
local headerCols = {
    {8, 28, "CENTER", "#"}, {52, 226, "LEFT", "Player"},
    {286, 100, "LEFT", "Choice"}, {406, 53, "RIGHT", "Roll"},
}
local head = CreateFrame("Frame",nil,panel)
head:SetPoint("TOPLEFT",17,-94)
head:SetSize(469,22)
local headerBg = head:CreateTexture(nil,"BACKGROUND")
headerBg:SetAllPoints()
headerBg:SetColorTexture(.15,.17,.21,.85)
local heading = {}
for i, col in ipairs(headerCols) do
    local f = label(head,"GameFontHighlightSmall","TOPLEFT",col[1],-5,col[2],col[3])
    f:SetText(col[4])
    f:SetTextColor(.78,.81,.88)
    heading[i]=f
end
local scroll = CreateFrame("ScrollFrame",nil,panel,"UIPanelScrollFrameTemplate")
scroll:SetPoint("TOPLEFT",17,-117)
scroll:SetPoint("BOTTOMRIGHT",-35,43)
local function scrollBy(sc,step)
    local max=sc:GetVerticalScrollRange() or 0
    local pos=sc:GetVerticalScroll() or 0
    sc:SetVerticalScroll(math.max(0,math.min(max,pos+step)))
end
local function wheelOn(frame, sc)
    frame:EnableMouseWheel(true)
    frame:SetScript("OnMouseWheel",function(_,delta) scrollBy(sc,-delta*48) end)
end
local content = CreateFrame("Frame",nil,scroll)
content:SetSize(469,1)
scroll:SetScrollChild(content)
wheelOn(scroll,scroll)
wheelOn(content,scroll)
local rows = {}
local colors = { Need={.47,.90,.53}, Greed={1,.82,.34}, Pass={.64,.68,.74}, Disenchant={.70,.63,.94} }
local neutral = {.85,.89,.95}
local muted = {.66,.70,.78}
local gold = {1,.81,.37}
local green = {.45,.9,.58}
local function getRow(n)
    local r = rows[n]
    if not r then
        r = CreateFrame("Button",nil,content)
        r:RegisterForClicks("LeftButtonUp")
        wheelOn(r,scroll)
        r:SetScript("OnClick", function(self) if self.entry then showDetail(self.entry) end end)
        r:SetSize(469,ROW_HEIGHT-1)
        r:SetPoint("TOPLEFT",0,-(n-1)*ROW_HEIGHT)
        r.band = r:CreateTexture(nil,"BACKGROUND")
        r.band:SetAllPoints()
        r.marker = r:CreateTexture(nil,"ARTWORK")
        r.marker:SetPoint("TOPLEFT")
        r.marker:SetPoint("BOTTOMLEFT")
        r.marker:SetWidth(3)
        r.cells = {}
        for i,col in ipairs(headerCols) do
            r.cells[i] = label(r,"GameFontHighlight","TOPLEFT",col[1],-5,col[2],col[3])
        end
        r.note = label(r,"GameFontHighlightSmall","TOPLEFT",8,-6,453)
        rows[n] = r
    end
    r.entry=nil
    r:EnableMouse(false)
    r:Show()
    return r
end
local function textRow(n,value,color)
    local r = getRow(n)
    for _,f in ipairs(r.cells) do f:Hide() end
    r.marker:Hide()
    r.band:SetColorTexture(0,0,0,0)
    r.note:SetText(value)
    r.note:SetTextColor(unpack(color or neutral))
    r.note:Show()
end
local function playerRow(n,p,d)
    local r = getRow(n)
    local winner = p == d.winner
    local choiceColor = colors[p.choice] or muted
    r.note:Hide()
    local values = {p.order or "?", p.name..(winner and "  |cff78e69bWinner|r" or ""),
        p.choice or (d.done and "No choice" or "Waiting"), p.roll or "-"}
    for i,f in ipairs(r.cells) do
        f:SetText(tostring(values[i]))
        f:SetTextColor(unpack(i==3 and choiceColor or (winner and green or neutral)))
        f:Show()
    end
    if winner then r.band:SetColorTexture(.075,.22,.13,.76)
    elseif n%2==0 then r.band:SetColorTexture(.12,.135,.17,.82)
    else r.band:SetColorTexture(.074,.086,.113,.84) end
    r.marker:SetColorTexture(choiceColor[1],choiceColor[2],choiceColor[3],p.choice and .9 or .25)
    r.marker:Show()
end

local function itemIcon(d)
    local id=tonumber(d.item:match("|Hitem:(%d+)"))
    if id and C_Item and C_Item.GetItemIconByID then
        local ok, icon=pcall(C_Item.GetItemIconByID,id)
        if ok then return safe(icon,"number") or safe(icon,"string") or 134400 end
        if diag then tick("iconError") end
    end
    return 134400
end
local function historyRow(n,d)
    local r=getRow(n)
    r.entry=d.id
    r:EnableMouse(true)
    r.note:Hide()
    r.marker:Hide()
    r.band:SetColorTexture(.09,.105,.145,n%2==0 and .95 or .58)
    local values={ n, d.item, d.winner and d.winner.name or
        (d.allPassed and "All passed" or (d.expired and "No result" or "Rolling...")),
        d.winner and d.winner.roll or "-" }
    for i,f in ipairs(r.cells) do
        f:SetText(tostring(values[i]))
        f:SetTextColor(unpack(i==3 and d.winner and green or neutral))
        f:Show()
    end
end

local footer = label(panel,"GameFontDisableSmall","BOTTOMLEFT",17,14,167)
local function button(name,x,width,cb)
    local b=CreateFrame("Button",nil,panel,"UIPanelButtonTemplate")
    b:SetSize(width,24)
    b:SetPoint("BOTTOMRIGHT",x,9)
    b:SetText(name)
    b:SetScript("OnClick",cb)
    return b
end
local function active() return demo or m end
local function displayed(s)
    if not s then return end
    return chosen and s.byID[chosen] or s.drops[#s.drops]
end
local function findIndex(s,d)
    for i,entry in ipairs(s.drops) do if d==entry then return i end end
    return 0
end
local function step(page)
    if mode=="overview" then scrollBy(scroll,-page*math.max(48,scroll:GetHeight()-ROW_HEIGHT)); return end
    local s = active()
    local d = displayed(s)
    if not d then return end
    local i = math.max(1,math.min(#s.drops,findIndex(s,d)+page))
    chosen = s.drops[i].id
    scroll:SetVerticalScroll(0)
    refresh()
end
button("History",-17,77,function() showHistory() end)
button("Newer",-100,68,function() step(1) end)
button("Older",-174,68,function() step(-1) end)
button("Reset",-248,57,function()
    local s=active()
    if s then s:reset() end
    if s==m then resetStarts() end
    chosen=nil
    scroll:SetVerticalScroll(0)
    sync()
end)

refresh=function()
    if not panel:IsShown() or not active() then return end
    local s = active()
    local d = displayed(s)
    panel:SetHeight(mode=="auto" and math.min(568,324+120*math.max(0,#pendingCards-1)) or 324)
    title:SetText(mode=="demo" and "Friday Night Loot Roll  |cffffbc59DEMO|r" or "Friday Night Loot Roll")
    for _,r in ipairs(rows) do r:Hide() end
    local n = 0
    heading[2]:SetText(mode=="overview" and "Item" or "Player")
    heading[3]:SetText(mode=="overview" and "Winner" or "Choice")
    if mode=="overview" then
        icon:Hide()
        item:SetText("Roll History")
        outcome:SetText(#s.drops>0 and "Select a row to see who rolled and in what order." or "No group loot recorded yet.")
        footer:SetText(("%d drops"):format(#s.drops))
        for i=#s.drops,1,-1 do n=n+1; historyRow(n,s.drops[i]) end
    elseif not d then
        icon:Hide()
        item:SetText("No group loot yet")
        outcome:SetText("New group rolls show automatically.")
        footer:SetText("History")
    else
        icon:SetTexture(itemIcon(d))
        icon:Show()
        item:SetText(d.item)
        if d.winner then
            outcome:SetText("Winner: "..d.winner.name.. (d.winner.roll and " ("..d.winner.roll..")" or "") ..
                (M.lateNeed(d) and "  |cffffbc59Need was last; all others Greeded|r" or ""))
        elseif d.allPassed then outcome:SetText("Everyone passed")
        elseif d.expired then outcome:SetText("No result recorded")
        else outcome:SetText("Rolling...") end
        footer:SetText(("History  %d/%d"):format(findIndex(s,d),#s.drops))
        for _,p in ipairs(M.ordered(d)) do n=n+1; playerRow(n,p,d) end
        if #d.players==0 then n=n+1; textRow(n,"Waiting for choices...",muted) end
    end
    if mode~="auto" then
        if mode~="overview" then n=n+1; textRow(n,"?  Choice order wasn't seen in loot chat",muted) end
        n=n+1; textRow(n,"Win tally  /  current group",gold)
        local wins=s:tally()
        if #wins==0 then n=n+1; textRow(n,"No confirmed wins yet.") end
        for _,w in ipairs(wins) do
            n=n+1
            textRow(n,("%s: %d total  (%d Need, %d Greed)"):format(w.name,w.total,w.Need,w.Greed))
        end
    end
    content:SetHeight(math.max(n*ROW_HEIGHT,scroll:GetHeight()))
end
panel:SetScript("OnShow",refresh)
panel:SetScript("OnHide",function()
    if byCode then return end
    if mode=="demo" then demo=nil end
    mode,chosen=nil,nil
end)
local function hide()
    if panel:IsShown() then byCode=true; panel:Hide(); byCode=false end
end
showHistory=function()
    demo,mode,chosen=nil,"overview",nil
    scroll:SetVerticalScroll(0)
    panel:Show()
    refresh()
end
showDetail=function(id)
    mode,chosen="history",id
    scroll:SetVerticalScroll(0)
    refresh()
end

local live=CreateFrame("Frame","FridayNightLootRollLive",UIParent,"BackdropTemplate")
live:SetSize(494,175)
live:SetPoint("TOPRIGHT",UIParent,"TOPRIGHT",-50,-186)
live:SetClampedToScreen(true)
live:SetMovable(true)
live:EnableMouse(true)
live:SetFrameStrata("DIALOG")
live:SetFrameLevel(math.max(25, (panel:GetFrameLevel() or 1)+5))
live:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",
    edgeSize=13,insets={left=3,right=3,top=3,bottom=3}})
live:SetBackdropColor(.036,.043,.060,.98)
live:SetBackdropBorderColor(.46,.49,.57,1)
live:Hide()
if UISpecialFrames then table.insert(UISpecialFrames,"FridayNightLootRollLive") end
local liveHeading=label(live,"GameFontNormal","TOPLEFT",16,-13,312)
liveHeading:SetText("Friday Night Loot Roll")
local liveDrag=CreateFrame("Frame",nil,live)
liveDrag:SetPoint("TOPLEFT",9,-5)
liveDrag:SetSize(314,29)
liveDrag:EnableMouse(true)
liveDrag:RegisterForDrag("LeftButton")
liveDrag:SetScript("OnDragStart",function() live:StartMoving() end)
liveDrag:SetScript("OnDragStop",function() live:StopMovingOrSizing() end)
local liveHistory=CreateFrame("Button",nil,live,"UIPanelButtonTemplate")
liveHistory:SetSize(72,23); liveHistory:SetPoint("TOPRIGHT",-38,-7)
liveHistory:SetText("History"); liveHistory:SetScript("OnClick",function() showHistory() end)
local liveClose=CreateFrame("Button",nil,live,"UIPanelCloseButton")
liveClose:SetPoint("TOPRIGHT",-3,-3)
local liveScroll=CreateFrame("ScrollFrame",nil,live,"UIPanelScrollFrameTemplate")
liveScroll:SetPoint("TOPLEFT",15,-36)
liveScroll:SetPoint("BOTTOMRIGHT",-32,10)
local liveContent=CreateFrame("Frame",nil,liveScroll)
liveContent:SetSize(445,1)
liveScroll:SetScrollChild(liveContent)
wheelOn(liveScroll,liveScroll)
wheelOn(liveContent,liveScroll)
local liveRows={}
local visibleCards={}
local hidingLive
local now = GetTime or function() return 0 end
local activeHolds, visibilityEpoch = {}, 0
local function budgetLeft(d,clock)
    local active=activeHolds[d]
    return (d.holdRemaining or 0)-(active and (clock-active.at) or 0)
end
local function pauseHold(d,clock)
    if activeHolds[d] then
        d.holdRemaining=math.max(0,budgetLeft(d,clock))
        activeHolds[d]=nil
    end
end
local function pauseAll(clock)
    for d in pairs(activeHolds) do pauseHold(d,clock) end
end
local function startHold(d,clock)
    if activeHolds[d] or not d.done or budgetLeft(d,clock)<=.000001 then return end
    local token={at=clock}
    activeHolds[d]=token
    if C_Timer and C_Timer.After then
        C_Timer.After(d.holdRemaining,function()
            if activeHolds[d]==token then
                d.holdRemaining=0
                activeHolds[d]=nil
                sync()
            end
        end)
    end
end
local function cardWasVisible(d)
    if not live:IsVisible() or (inCombat and db.hideInCombat) then return false end
    for _,card in ipairs(visibleCards) do if card==d then return true end end
    return false
end
live:SetScript("OnHide",function()
    pauseAll(now())
    visibilityEpoch=visibilityEpoch+1
    if not hidingLive and not live:IsShown() then
        tick("dismiss")
        if diag then diag.reason="manually dismissed" end
        for _,d in ipairs(visibleCards) do d.dismissed=true end
    end
end)
live:SetScript("OnShow",function()
    -- A parent-frame show (for example, toggling the UI back on) has no loot event.
    if C_Timer and C_Timer.After then C_Timer.After(0,function() if sync then sync() end end) end
end)
local function liveRow(n, cls)
    local r=liveRows[n]
    if not r then
        r=CreateFrame("Frame",nil,liveContent)
        r:SetWidth(445)
        wheelOn(r,liveScroll)
        r.band=r:CreateTexture(nil,"BACKGROUND")
        r.band:SetAllPoints()
        r.icon=r:CreateTexture(nil,"ARTWORK")
        r.icon:SetPoint("TOPLEFT",7,-3)
        r.icon:SetSize(29,29)
        r.caption=label(r,"GameFontNormal","TOPLEFT",46,-5,386)
        r.detail=label(r,"GameFontDisableSmall","TOPLEFT",46,-21,386)
        r.result=label(r,"GameFontNormalLarge","TOPLEFT",46,-24,386)
        r.cells={}
        local liveX={7,48,270,394}
        for i, col in ipairs(headerCols) do
            r.cells[i]=label(r,"GameFontHighlightSmall","TOPLEFT",liveX[i],-3,i==2 and 213 or col[2]-6,col[3])
        end
        liveRows[n]=r
    end
    r.icon:Hide(); r.caption:Hide(); r.detail:Hide(); r.result:Hide()
    for _,f in ipairs(r.cells) do f:Hide() end
    r:Show()
    return r
end
local function paintLive(cards)
    visibleCards=cards
    if #cards==0 then
        if live:IsShown() then hidingLive=true; live:Hide(); hidingLive=false end
        return
    end
    local row,y=0,0
    for _,r in ipairs(liveRows) do r:Hide() end
    local function place(h)
        row=row+1
        local r=liveRow(row)
        r:ClearAllPoints(); r:SetPoint("TOPLEFT",0,-y); r:SetHeight(h-1)
        y=y+h
        return r
    end
    local function cells(values,color,isHeader,isWinner)
        local r=place(isHeader and 18 or 21)
        if isHeader then r.band:SetColorTexture(.16,.18,.23,.94)
        elseif isWinner then r.band:SetColorTexture(.075,.22,.13,.76)
        elseif row%2==0 then r.band:SetColorTexture(.12,.135,.17,.82)
        else r.band:SetColorTexture(.074,.086,.113,.84) end
        for i,f in ipairs(r.cells) do
            f:SetText(tostring(values[i]))
            f:SetTextColor(unpack(i==3 and color or (isWinner and green or (isHeader and muted or neutral))))
            f:Show()
        end
    end
    for _,d in ipairs(cards) do
        if y>0 then y=y+8 end
        local r=place(d.done and 48 or 38)
        r.band:SetColorTexture(.11,.12,.168,.98)
        r.icon:SetTexture(itemIcon(d)); r.icon:Show()
        r.caption:SetText(d.item); r.caption:Show()
        if d.winner then
            r.result:SetText("Winner: "..d.winner.name.."  /  "..(d.winner.roll or "roll not shown"))
            r.result:SetTextColor(unpack(green)); r.result:Show()
        elseif d.allPassed then
            r.result:SetText("Everyone passed")
            r.result:SetTextColor(unpack(muted)); r.result:Show()
        else
            r.detail:SetText("Rolling..."); r.detail:Show()
        end
        cells({"#","Player","Choice","Roll"},muted,true)
        for _,p in ipairs(M.ordered(d)) do
            cells({p.order or "?",p.name,p.choice or (d.done and "No choice" or "Waiting"),p.roll or "-"},
                colors[p.choice] or muted,false,p==d.winner)
        end
        if #d.players==0 and not d.done then cells({"","Waiting for choices","",""},muted,false) end
    end
    local visibleHeight=math.min(475, math.max(125,y))
    live:SetHeight(visibleHeight+48)
    liveContent:SetHeight(math.max(y,visibleHeight))
    local position=liveScroll:GetVerticalScroll() or 0
    liveScroll:SetVerticalScroll(math.min(position,math.max(0,y-visibleHeight)))
    live:Show()
end

local starts, startSeq = {}, 0
resetStarts=function() for _,s in pairs(starts) do s.expired=true end end
local START_MATCH_WINDOW = 4
local function itemKey(link)
    return link and link:match("|Hitem:([^|]+)|h")
end
local function pair(d,s)
    d.startID=s.rollID
    s.canonical=d
    -- A manually dismissed placeholder stays dismissed once its authoritative ID arrives.
    if s.dismissed then d.dismissed=true end
end
local function matchStart(d)
    if d.startID then return end
    local key=itemKey(d.item)
    if not key then return end
    local oldest
    for _,s in pairs(starts) do
        if not s.canonical and not s.expired and s.epoch==d.epoch and s.key==key
            and math.abs(d.seenAt-s.seenAt)<=START_MATCH_WINDOW and (not oldest or s.serial<oldest.serial) then oldest=s end
    end
    if oldest then pair(d,oldest) end
end
local function onStart(rollID, duration)
    if not GetLootRollItemLink or starts[rollID] then return end
    local ok,link=pcall(GetLootRollItemLink,rollID)
    link=ok and safe(link,"string")
    if not link then tick("missingLink"); return end
    tick("linkedStart")
    local key=itemKey(link)
    if not key then return end
    startSeq=startSeq+1
    local s={item=link,key=key,players={},epoch=m.groupEpoch,serial=startSeq,rollID=rollID,seenAt=now()}
    starts[rollID]=s
    for i=#m.drops,1,-1 do
        local d=m.drops[i]
        if not d.startID and d.observed and d.epoch==s.epoch and itemKey(d.item)==key
            and math.abs(s.seenAt-d.seenAt)<=START_MATCH_WINDOW then
            pair(d,s)
            break
        end
    end
    local seconds=math.min(180,math.max(5,(duration or 95000)/1000+4))
    if C_Timer and C_Timer.After then
        C_Timer.After(seconds,function()
            if starts[rollID]==s then
                s.expired=true
                starts[rollID]=nil
                sync()
            end
        end)
    end
end

sync=function()
    if not m then return end
    local cards={}
    local clock=now()
    for _,d in ipairs(m.drops) do
        local visibleResult=d.done and budgetLeft(d,clock)>.000001
        if d.epoch==m.groupEpoch and d.observed and (visibleResult or (not d.done and not d.expired)) and not d.dismissed then
            cards[#cards+1]=d
        end
    end
    for _,s in pairs(starts) do
        if s.epoch==m.groupEpoch and not s.canonical and not s.expired and not s.dismissed then cards[#cards+1]=s end
    end
    if preview and not preview.dismissed and (not preview.done or budgetLeft(preview,clock)>.000001) then cards[#cards+1]=preview end
    table.sort(cards,function(a,b)
        if a.seenAt==b.seenAt then return (a.id or a.serial)<(b.id or b.serial) end
        return a.seenAt<b.seenAt
    end)
    diag.pending=#cards
    diag.combat=inCombat
    diag.hideInCombat=db.hideInCombat
    local hiddenForCombat=inCombat and db.hideInCombat and #cards>0
    if hiddenForCombat then
        diag.reason="hidden in combat"
        cards={}
    elseif #cards>0 then diag.reason="active rolls"
    elseif diag.lastEvent=="award" or diag.lastEvent=="allPass" then diag.reason="roll resolved"
    elseif diag.lastEvent=="dismiss" then diag.reason="manually dismissed"
    else diag.reason="no active rolls" end
    local wasShown=live:IsShown()
    local ok,err=pcall(paintLive,cards)
    diag.shown=live:IsShown()
    diag.visible=not not live:IsVisible()
    if diag.shown then
        local x,y=live:GetCenter()
        local width,height=UIParent:GetWidth(),UIParent:GetHeight()
        diag.onScreen=not not (x and y and width and height and x>=0 and y>=0 and x<=width and y<=height)
    else diag.onScreen=false end
    local eligible={}
    if ok and diag.visible and diag.onScreen then
        for _,d in ipairs(cards) do eligible[d]=true end
    end
    for d in pairs(activeHolds) do if not eligible[d] then pauseHold(d,clock) end end
    for d in pairs(eligible) do startHold(d,clock) end
    if not ok then
        tick("paintError")
        diag.reason="popup render error"
        if type(err)=="string" then
            if err:find("secret",1,true) then diag.errorKind="restricted value"
            elseif err:find("nil value",1,true) then diag.errorKind="missing value"
            elseif err:find("unsupported",1,true) then diag.errorKind="unsupported UI operation"
            else diag.errorKind="Lua rendering error" end
        end
    elseif diag.shown and not diag.visible then diag.reason="parent UI hidden"
    elseif diag.shown and not diag.onScreen then diag.reason="popup outside viewport"
    elseif diag.shown and not wasShown then tick("show")
    elseif not diag.shown and wasShown then tick("hide") end
    refresh()
end

local function resolved(d)
    if not d or d.reportedResolution then return end
    local clock=now()
    d.observedScores=d.observedScores or {}
    for _, p in ipairs(d.players) do
        if p.roll and p.roll>0 and d.observedScores[p]~=p.roll then
            d.observedScores[p]=p.roll
            d.lastScoreAt=clock
            d.lastScoreEpoch=cardWasVisible(d) and visibilityEpoch or nil
        end
    end
    if not d.done then return end
    if d.allPassed then tick("allPass")
    elseif d.winner then tick("award")
    else return end
    d.reportedResolution=true
    if d.dismissed then return end
    -- Only charge prior time if the final score actually appeared on this continuously visible card.
    local elapsed=0
    if not d.allPassed and d.lastScoreAt and d.lastScoreEpoch==visibilityEpoch
        and cardWasVisible(d) and clock-d.lastScoreAt<=1 then elapsed=clock-d.lastScoreAt end
    d.holdRemaining=HOLD_SECONDS-elapsed
end
local function markObserved(d)
    if not d or d.observed then return end
    d.observed,d.seenAt=true,now()
    matchStart(d)
    if not d.done and C_Timer and C_Timer.After then
        C_Timer.After(PENDING_SECONDS,function()
            if m and m.byID[d.id]==d and not d.done then d.expired=true; sync() end
        end)
    end
end
local function register(name)
    local ok=pcall(event.RegisterEvent,event,name)
    if diag and not ok then diag.unavailable=diag.unavailable or {}; diag.unavailable[#diag.unavailable+1]=name end
end
local function call(fn,...)
    if not fn then return end
    local ok,result=pcall(fn,...)
    if ok then return safe(result,"table") end
end
local mapButton
local function setupMinimap()
    if not Minimap or mapButton then return end
    mapButton=CreateFrame("Button","FridayNightLootRollMinimapButton",Minimap)
    mapButton:SetSize(32,32)
    mapButton:SetFrameLevel(Minimap:GetFrameLevel()+8)
    -- The glyph and rim share an alpha-transparent texture, so they cannot drift apart.
    local art=mapButton:CreateTexture(nil,"ARTWORK")
    art:SetSize(28,28)
    art:SetPoint("CENTER",mapButton,"CENTER",0,0)
    art:SetTexture("Interface\\AddOns\\FridayNightLootRoll\\Media\\LootRollIcon")
    mapButton:RegisterForClicks("LeftButtonUp","RightButtonUp")
    mapButton:RegisterForDrag("LeftButton")
    local function position()
        local a=db.iconAngle or 253
        local r=math.rad(a)
        mapButton:ClearAllPoints()
        mapButton:SetPoint("CENTER",Minimap,"CENTER",(Minimap:GetWidth()/2+5)*math.cos(r),(Minimap:GetHeight()/2+5)*math.sin(r))
    end
    mapButton:SetScript("OnDragStart",function(self)
        self:SetScript("OnUpdate",function()
            local x,y=GetCursorPosition()
            local scale=Minimap:GetEffectiveScale()
            local cx,cy=Minimap:GetCenter()
            if not cx or not cy or not scale or scale==0 then return end
            local atan2=math.atan2 or atan2
            if atan2 then db.iconAngle=math.deg(atan2(y/scale-cy,x/scale-cx)); position() end
        end)
    end)
    mapButton:SetScript("OnDragStop",function(self) self:SetScript("OnUpdate",nil) end)
    mapButton:SetScript("OnClick",function(_,key)
        if key=="RightButton" then showSettings() else showHistory() end
    end)
    mapButton:SetScript("OnEnter",function(self)
        art:SetAlpha(.8)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self,"ANCHOR_LEFT")
        GameTooltip:AddLine("Friday Night Loot Roll")
        GameTooltip:AddLine("Left click: History",.88,.88,.88)
        GameTooltip:AddLine("Right click: Settings",.88,.88,.88)
        GameTooltip:AddLine("Drag to reposition",.7,.7,.7)
        GameTooltip:Show()
    end)
    mapButton:SetScript("OnLeave",function() art:SetAlpha(1); if GameTooltip then GameTooltip:Hide() end end)
    position()
end
local function groupSignature()
    if not IsInGroup or not IsInGroup() then return "solo" end
    return "group"
end
register("PLAYER_LOGIN")
event:SetScript("OnEvent",function(_,e,a,b)
    if e=="PLAYER_LOGIN" then
        m=M.new(safe(UnitName("player"),"string"))
        if type(FridayNightLootRollDB)~="table" then FridayNightLootRollDB={} end
        db=FridayNightLootRollDB
        if type(db.hideInCombat)~="boolean" then db.hideInCombat=true end
        if type(db.diag)=="table" and db.diag.version=="0.1.8" then db.previousDiag=db.diag
        else db.previousDiag=nil end
        diag={version="0.1.8",reason="waiting for group roll",pending=0,shown=false,visible=false}
        db.diag=diag
        group=groupSignature()
        setupMinimap()
        inCombat=not not (InCombatLockdown and InCombatLockdown())
        for _,name in ipairs({"GROUP_ROSTER_UPDATE","PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED","CHAT_MSG_LOOT","START_LOOT_ROLL",
            "LOOT_HISTORY_UPDATE_DROP","LOOT_HISTORY_UPDATE_ENCOUNTER","LOOT_HISTORY_ONE_HUNDRED_ROLL"}) do register(name) end
        return
    end
    if not m then return end
    if e=="PLAYER_REGEN_DISABLED" then inCombat=true; tick("combatEnter")
    elseif e=="PLAYER_REGEN_ENABLED" then inCombat=false; tick("combatLeave")
    elseif e=="GROUP_ROSTER_UPDATE" then
        local new=groupSignature()
        if new~=group then m.groupEpoch=m.groupEpoch+1; m.priorWins={}; group=new end
    elseif e=="START_LOOT_ROLL" then
        tick("start")
        local id, duration=safe(a,"number"),safe(b,"number")
        if id then
            onStart(id,duration)
            if not starts[id] and C_Timer and C_Timer.After then
                C_Timer.After(.1,function() onStart(id,duration); sync() end)
            end
        else tick("restrictedStart") end
    elseif e=="CHAT_MSG_LOOT" then
        local msg=safe(a,"string")
        if msg and msg:find("|HlootHistory:",1,true) then tick("groupChat")
        elseif not msg then tick("restrictedChat") end
        local d=m:chat(msg)
        if d then tick("matchedChat") end
        if d and d.encounter and C_LootHistory then
            m:native(d.encounter,d.id,call(C_LootHistory.GetSortedInfoForDrop,d.encounter,d.id),false)
        end
        markObserved(d)
        resolved(d)
    elseif C_LootHistory then
        local encounter,id=safe(a,"number"),safe(b,"number")
        if encounter and id then
            tick("native")
            local d=m:native(encounter,id,call(C_LootHistory.GetSortedInfoForDrop,encounter,id),true)
            if d then tick("nativeMatch") end
            markObserved(d)
            resolved(d)
        elseif encounter then
            local drops=call(C_LootHistory.GetSortedDropsForEncounter,encounter)
            if drops then
                for i=1,100 do
                    local d=safe(drops[i],"table")
                    if not d then break end
                    resolved(m:native(encounter,nil,d,false))
                end
            end
        end
    end
    sync()
end)

SLASH_FRIDAYNIGHTLOOTROLL1="/fnlr"
SlashCmdList.FRIDAYNIGHTLOOTROLL=function(cmd)
    cmd=(cmd or ""):lower():match("^%s*(.-)%s*$")
    if cmd=="popup" then
        if not m then return end
        previewSeq=(previewSeq or 0)+1
        local p={id=-previewSeq,seenAt=now(),item="|cff0070dd|Hitem:7717|h[Ravager (popup preview)]|h|r",
            players={{name="Rook",order=1,choice="Greed"},{name="Moss",order=2,choice="Greed"},
                {name="You",order=3,choice="Need"}}}
        preview=p
        if C_Timer and C_Timer.After then C_Timer.After(2,function()
            if preview~=p then return end
            p.players[1].roll,p.players[2].roll,p.players[3].roll=68,85,100
            p.winner,p.done=p.players[3],true
            if not p.dismissed then p.holdRemaining=HOLD_SECONDS end
            sync()
        end) end
        tick("preview")
        sync()
        if inCombat and db.hideInCombat then
            print("Friday Night Loot Roll: preview queued until you leave combat.")
        end
    elseif cmd=="status" then
        if not diag then return end
        local function status(label,d)
            print(("FNLR %s %s | %s | pending %d | start %d (%d linked) | chat %d/%d | native %d/%d | awards %d | errors %d"):format(
                d.version,label,d.reason or "unknown",d.pending or 0,d.start or 0,d.linkedStart or 0,d.matchedChat or 0,d.groupChat or 0,
                d.nativeMatch or 0,d.native or 0,d.award or 0,d.paintError or 0))
        end
        status("current",diag)
        print(("FNLR popup: %s, visible %s, in combat %s, hide in combat %s"):format(
            diag.shown and "shown" or "hidden",diag.visible and "yes" or "no",
            inCombat and "yes" or "no",db.hideInCombat and "on" or "off"))
        if db.previousDiag then status("previous",db.previousDiag) end
        if diag.errorKind then print("FNLR renderer: "..diag.errorKind) end
        if diag.unavailable then print("FNLR events unavailable: "..table.concat(diag.unavailable,", ")) end
    elseif cmd=="demo" then
        demo,chosen,mode=M.new("You"),nil,"demo"
        local link="|Hitem:7717|h[Ravager (sample)]|h"
        local prefix="|HlootHistory:1|h[Loot]|h: "
        for _,part in ipairs({"","Rook has selected Greed for: ","Moss has selected Greed for: ",
            "You have selected Need for: ","Need Roll - 100 for ","You won: "}) do
            demo:chat(prefix..part..link..(part=="Need Roll - 100 for " and " by You" or ""))
        end
        scroll:SetVerticalScroll(0)
        panel:Show()
        refresh()
    elseif cmd=="live" then
        demo,chosen,mode=nil,nil,nil
        hide()
        sync()
    elseif cmd=="history" then
        showHistory()
    elseif cmd=="settings" then
        showSettings()
    elseif cmd=="" then
        if panel:IsShown() and (mode=="history" or mode=="overview") then panel:Hide() else showHistory() end
    else
        print("Friday Night Loot Roll: /fnlr history opens history; /fnlr settings opens settings; /fnlr popup previews live; /fnlr status explains visibility.")
    end
end
