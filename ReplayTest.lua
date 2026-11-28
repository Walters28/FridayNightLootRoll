local root, capture = ...
local A = {}
assert(loadfile(root .. "/FridayNightLootRoll/Model.lua"))("FridayNightLootRoll", A)
local M = A.Model
local self = "Tester"
local live = M.new(self)
local item = "|cff0070dd|Hitem:7717:0|h[Ravager]|h|r"
local newer = M.new("Tester")
local function send(id, a, b)
    return newer:chat("|HlootHistory:"..id.."|h[Loot]|h: "..a..item..(b or ""))
end
send(1,"")
send(2,"")
send(1,"First has selected Greed for: ")
send(1,"First has selected Greed for: ")
send(2,"You passed on: ")
send(1,"You have selected Need for: ")
send(1,"Need Roll - 80 for "," by Tester")
send(1,"Tester won: ")
send(1,"Tester won: ")
send(2,"Everyone passed on: ")
newer:native(9,1,{rollInfos={{playerName="First", playerGUID="P1",state=3,roll=100},{playerName="Tester", playerGUID="P2",state=0,roll=80,isSelf=true}},winner={playerName="Tester",playerGUID="P2",roll=80}},true)
local d1, d2 = newer.byID[1], newer.byID[2]
assert(d1.winner.roll==80 and d1.players[1].roll == 100 and M.lateNeed(d1))
assert(d2.done and d2.allPassed and not d2.winner)
assert(d2.players[1].choice=="Pass" and d2.players[1].order==1)
assert(#newer:tally()==1 and newer:tally()[1].total==1)
newer:native(9,3,{itemHyperlink=item,rollInfos={{playerName="NeverVoted", state=4},{playerName="Watcher",state=3,roll=88}},winner={playerName="Watcher",roll=88}},true)
assert(not newer.byID[3].players[1].choice)
assert(not newer.byID[3].players[2].order)
assert(not M.lateNeed(newer.byID[3]))
newer:native(9,4,{itemHyperlink=item,rollInfos={{playerName="Lone",state=5}},allPassed=true},false)
assert(not newer.byID[4])
assert(not newer:chat("Tester won: "..item)) -- untagged ambiguity
newer:reset()
assert(#newer.drops == 0 and #newer:tally() == 0)
send(1,"Tester won: ")
newer:native(9,1,{itemHyperlink=item,winner={playerName="Tester",roll=80}},true)
assert(#newer.drops == 0 and #newer:tally() == 0)
send(4,"Tester won: ")
assert(#newer.drops == 1 and newer:tally()[1].total == 1)
print("PASS: concurrent identical-item drops, duplicate events, all pass, no roll, authoritative lower winner, late Need, reset and stale snapshots.")

local frames, known = {}, {}
local stub = {}
stub.__index = function(_,k)
    if k=="GetCenter" then return function() return 69,69 end end
    if k=="IsVisible" then return function(self)
        local parent=rawget(self,"parent")
        return self.shown==true and (not parent or parent.shown~=false)
    end end
    if k=="IsShown" then return function(self) return self.shown==true end end
    if k=="Show" then return function(self)
        if self.shown==true then return end
        self.shown=true; local cb=rawget(self,"OnShow"); if cb then cb(self) end
    end end
    if k=="Hide" then return function(self)
        if not self.shown then return end
        self.shown=false; local cb=rawget(self,"OnHide"); if cb then cb(self) end
    end end
    if k=="SetScript" then return function(self,event,cb) self[event]=cb end end
    if k=="SetHeight" then return function(self,value) self.height=value end end
    if k=="GetHeight" then return function(self) return rawget(self,"height") or 140 end end
    if k=="GetWidth" then return function() return 140 end end
    if k=="GetFrameLevel" then return function() return 3 end end
    if k=="SetText" then return function(self,value) self.text=value end end
    if k=="GetChecked" then return function(self) return self.checked==true end end
    if k=="SetChecked" then return function(self,value) self.checked=value end end
    if k=="SetScrollChild" then return function(self,child) self.child=child end end
    if k=="GetVerticalScrollRange" then return function(self)
        return math.max(0,self.child:GetHeight()-self:GetHeight())
    end end
    if k=="SetVerticalScroll" then return function(self,value) self.pos=value end end
    if k=="GetVerticalScroll" then return function(self) return self.pos or 0 end end
    if k=="SetTexture" then return function(self,value) self.texture=value end end
    if k=="SetSize" then return function(self,w,h) self.size={w,h} end end
    if k=="SetPoint" then return function(self,...) self.point={...} end end
    if k=="SetAlpha" then return function(self,value) self.alpha=value end end
    if k=="CreateFontString" or k=="CreateTexture" then return function(self,_,_,style)
        local v=setmetatable({shown=true,height=140,pos=0,style=style,owner=self},stub); frames[#frames+1]=v; return v
    end end
    return function() end
end
function CreateFrame(kind,name,parent)
    local f = setmetatable({shown=true,kind=kind,pos=0,parent=parent,height=140},stub)
    frames[#frames+1]=f
    if name then known[name]=f end
    return f
end
UIParent=setmetatable({shown=true},stub)
SlashCmdList={}
UISpecialFrames={}
UnitName=function() return "Tester" end
IsInGroup=function() return true end
Minimap=setmetatable({},stub)
C_Item = {GetItemIconByID=function() error("simulated unsupported icon") end}
local time=20
GetTime=function() return time end
local timers={}
C_Timer={After=function(delay,fn)
    timers[#timers+1]={when=time+delay,fn=fn}
end}
local function advance(target)
    assert(target>=time, "clock must move forward")
    while true do
        local nextI
        for i, timer in ipairs(timers) do
            if timer.when<=target and (not nextI or timer.when<timers[nextI].when) then nextI=i end
        end
        if not nextI then break end
        local timer=table.remove(timers,nextI)
        time=timer.when
        timer.fn()
    end
    time=target
end
local record,links={},{}
GetLootRollItemLink=function(id) return links[id] end
C_LootHistory={
   GetSortedInfoForDrop=function(_,id) return record[id] end,
   GetSortedDropsForEncounter=function() return {} end,
}
FridayNightLootRollDB={hideInCombat=true}
assert(loadfile(root .. "/FridayNightLootRoll/Window.lua"))("FridayNightLootRoll", A)
local function event(e,a,b) frames[1].OnEvent(frames[1],e,a,b) end
local win=known.FridayNightLootRollWindow
local popup=known.FridayNightLootRollLive
local settings=known.FridayNightLootRollSettings
local checkbox=known.FridayNightLootRollCombatCheck
local function chat(id,prefix,loot)
    event("CHAT_MSG_LOOT","|HlootHistory:"..id.."|h[Loot]|h: "..prefix..(loot or item))
end
event("PLAYER_LOGIN")
local map=assert(known.FridayNightLootRollMinimapButton)
local artwork, count = nil, 0
for _, f in ipairs(frames) do
    if rawget(f,"owner")==map then artwork=f; count=count+1 end
end
assert(count==1 and artwork.texture=="Interface\\AddOns\\FridayNightLootRoll\\Media\\LootRollIcon")
assert(artwork.size[1]==28 and artwork.size[2]==28)
assert(artwork.point[1]=="CENTER" and artwork.point[2]==map and artwork.point[3]=="CENTER")
map.OnEnter(map); assert(artwork.alpha==.8)
map.OnLeave(map); assert(artwork.alpha==1)
print("PASS: centered minimap artwork, single texture, hover.")

local d=FridayNightLootRollDB.diag
assert(d.version=="0.1.8")
assert(not win:IsShown() and not settings:IsShown() and not popup:IsShown())
local function roll(id, score, name, loot)
    event("CHAT_MSG_LOOT","|HlootHistory:"..id.."|h[Loot]|h: Need Roll - "..score.." for "..(loot or item).." by "..name)
end
local function textInPopup(want, style)
    for _,v in ipairs(frames) do
        if v.text==want and v:IsShown() and (not style or v.style==style) then return true end
    end
end
local function textWasPainted(want)
    for _,v in ipairs(frames) do if v.text==want then return true end end
end
map.OnClick(map,"RightButton")
assert(settings:IsShown() and checkbox:GetChecked())
map.OnClick(map,"RightButton")
assert(not settings:IsShown())
SlashCmdList.FRIDAYNIGHTLOOTROLL("popup")
assert(popup:IsShown() and d.preview==1 and d.start==nil and d.award==nil)
advance(22)
assert(popup:IsShown() and textInPopup("Winner: You  /  100","GameFontNormalLarge"))
assert(textInPopup("68") and textInPopup("85"))
advance(26.99)
assert(popup:IsShown())
advance(27)
assert(not popup:IsShown() and d.award==nil)

map.OnClick(map,"LeftButton")
assert(win:IsShown() and not popup:IsShown())
links[11]=item
event("START_LOOT_ROLL",11,60000)
assert(win:IsShown() and popup:IsShown())
chat(101,"You have selected Need for: ")
chat(101,"Other has selected Greed for: ")
roll(101,90,"Tester")
roll(101,40,"Other")
advance(27.5)
roll(101,40,"Other") -- duplicate score is not a new roll timestamp
chat(101,"Tester won: ")
assert(popup:IsShown() and d.award==1 and textInPopup("Winner: Tester  /  90","GameFontNormalLarge"))
assert(textInPopup("40"))

advance(30)
local second="|Hitem:12345|h[Second Item]|h"
links[12]=second
event("START_LOOT_ROLL",12,60000)
chat(102,"",second)
record[102]={itemHyperlink=second,winner={playerName="Other",roll=71},rollInfos={{playerName="Other",state=3,roll=71}}}
event("LOOT_HISTORY_UPDATE_DROP",0,102)
assert(win:IsShown() and popup:IsShown() and d.pending==2 and d.award==2)
advance(31.5)
chat(101,"Tester won: ")
event("LOOT_HISTORY_UPDATE_DROP",0,102)
assert(d.award==2)
advance(32)
assert(popup:IsShown() and d.pending==1 and textInPopup("Winner: Other  /  71","GameFontNormalLarge"))
advance(34.99)
assert(popup:IsShown())
advance(35)
assert(not popup:IsShown() and d.pending==0 and win:IsShown())

chat(103,"")
chat(103,"Everyone passed on: ")
assert(popup:IsShown() and textInPopup("Everyone passed","GameFontNormalLarge") and d.allPass==1)
advance(40)
assert(not popup:IsShown())

chat(104,"")
chat(104,"Tester won: ")
assert(popup:IsShown())
advance(41.25)
event("PLAYER_REGEN_DISABLED")
assert(not popup:IsShown())
chat(105,"")
chat(105,"Other won: ")
assert(not popup:IsShown() and d.award==4)
advance(53)
event("PLAYER_REGEN_ENABLED")
assert(popup:IsShown() and d.pending==2 and win:IsShown())
chat(104,"Tester won: ")
chat(105,"Other won: ")
advance(56.74)
assert(popup:IsShown() and d.pending==2)
advance(56.75)
assert(popup:IsShown() and d.pending==1)
advance(57.99)
assert(popup:IsShown())
advance(58)
assert(not popup:IsShown() and d.award==4)
assert(textWasPainted("Other"))

-- Dismissal while pending is still final.
chat(106,"")
assert(popup:IsShown())
popup:Hide()
chat(106,"Tester won: ")
assert(not popup:IsShown() and d.award==5)

-- A delayed confirmation gets a full five seconds.
chat(107,"")
roll(107,92,"Tester")
advance(60)
assert(popup:IsShown() and d.award==5 and not textInPopup("Winner: Tester  /  92"))
chat(107,"Tester won: ")
advance(64.99)
assert(popup:IsShown() and textInPopup("Winner: Tester  /  92","GameFontNormalLarge"))
advance(65)
assert(not popup:IsShown() and d.award==6)

-- Changing the setting during combat resumes/pauses instead of resetting the window.
event("PLAYER_REGEN_DISABLED")
chat(108,"Other won: ")
SlashCmdList.FRIDAYNIGHTLOOTROLL("settings")
assert(settings:IsShown() and not popup:IsShown())
checkbox:SetChecked(false)
checkbox.OnClick(checkbox)
assert(popup:IsShown())
advance(67)
checkbox:SetChecked(true)
checkbox.OnClick(checkbox)
assert(not popup:IsShown())
advance(75)
event("PLAYER_REGEN_ENABLED")
advance(77.99)
assert(popup:IsShown())
advance(78)
assert(not popup:IsShown())

-- Parent visibility changes keep the logical frame shown but pause the timer.
chat(109,"Tester won: ")
advance(79)
UIParent.shown=false
popup.OnHide(popup)
assert(popup:IsShown() and not popup:IsVisible())
advance(90)
UIParent.shown=true
popup.OnShow(popup)
advance(93.99)
assert(popup:IsVisible())
advance(94)
assert(not popup:IsShown())

print("PASS: five visible seconds; award in combat, overlapping/resumed cards, duplicate events, combat toggle, parent hiding, manual dismiss, and delayed confirmation.")

for i=300,318 do chat(i,"Tester won: ") end
local historyScroll,rowButton,older,newer,reset
for _,f in ipairs(frames) do
    if f.parent==win and f.kind=="ScrollFrame" then historyScroll=f end
    if f.text=="Older" then older=f end
    if f.text=="Newer" then newer=f end
    if f.text=="Reset" then reset=f end
    if f.kind=="Button" and rawget(f,"entry") then rowButton=f end
end
assert(historyScroll and rowButton and historyScroll:GetVerticalScrollRange()>0)
rowButton.OnMouseWheel(rowButton,-1)
assert(historyScroll:GetVerticalScroll()==48)
older.OnClick(older)
assert(historyScroll:GetVerticalScroll()>48)
newer.OnClick(newer)
assert(historyScroll:GetVerticalScroll()==48)
rowButton.OnClick(rowButton)
assert(historyScroll:GetVerticalScroll()==0)
reset.OnClick(reset)
assert(not popup:IsShown())
print("PASS: History overflow, wheel over clickable row, Older/Newer page scroll, item details & Reset.")

