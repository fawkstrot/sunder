exec(open('work/test_whisper_preview.py', encoding='utf-8').read())
lua.execute('''
cfg.previewSound=true;cfg.previewAutoNotify=true
W:StartPreview()
local beforeSounds=soundsPlayed
W:GeneratePreviewBatch()
assert(W.previewNotificationCount==50 and soundsPlayed==beforeSounds+1,"batch did not create 50 messages with a single sound")
assert(W.previewBody:GetTextColor()==1,"real FontableFrameMixin failed to render preview font")
cfg.previewConversations=30;cfg.previewLines=200;W:StartPreview()
assert(#W.previewConversations==30 and #W.previewConversations[30].lines==200)
-- Snapshot row identities so this check does not depend on the random recipient.
local function snapshot(lines)
 assert(#lines==200)
 return {first=lines[1],second=lines[2],last=lines[200]}
end
local function checkAppend(lines,before,source)
 assert(#lines==200,source.." exceeded the preview line limit")
 assert(lines[1]==before.second and lines[199]==before.last,source.." evicted the wrong line")
 for _,line in ipairs(lines) do assert(line~=before.first,source.." retained the oldest line") end
 assert(lines[200]~=before.last and #lines[200].text>0,source.." dropped the new line")
 return lines[200]
end
local seeded={}
for _,person in ipairs(W.previewSamples) do seeded[person]=snapshot(person.lines) end
W:GeneratePreviewNotification()
local full
for person,before in pairs(seeded) do
 if person.lines[#person.lines]~=before.last then
  assert(not full,"one notification changed multiple people")
  full=person.lines
  local line=checkAppend(full,before,"notification")
  assert(line.outgoing==false and line.time==GetServerTime())
 end
end
assert(full,"notification never reached a full buffer")
-- Exercise the other writer with a real simulation and a prefilled transcript.
W:StartMessageSimulation()
local person=W.previewSamples[1]
person.lines=full
local before=snapshot(person.lines)
now=now+5
W:PlaySimulationEvent({at=0,person=person,text="Delayed reply",outgoing=true})
local line=checkAppend(person.lines,before,"simulation")
assert(line.outgoing and line.text=="Delayed reply" and line.time==GetServerTime()-5)
cfg.previewConversations=3;cfg.previewLines=5;W:StartPreview()
assert(not W.previewTabs[4]:IsShown(),"pooled sample tabs leaked after reset")
W:ClearPreviewData()
assert(#W.previewBody.rows==0 and not cfg.previewAutoNotify,"clear left sample text or auto generation")
assert(not W.previewActive and not W.previewFrame:IsShown() and W.hubContent:IsShown() and W.tabScroll:IsShown())
assert(not W.hubActionButtons.Reply.disabled and W.previewConversations==nil)
''')
