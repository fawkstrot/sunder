"""Room settings use the real profile and shared settings tree."""
from work.settings_fixture import settings_runtime

lua = settings_runtime()
lua.execute("""
local groups = options.args.chat.args
local guild,party = groups.guild.args,groups.party.args
local profile,character = core.db.profile,core.db.char
local g,p = profile.guildChat,profile.partyChat

assert(guild.enabled.order < guild.open.order and party.enabled.order < party.open.order)
guild.offline.set(nil,true)
guild.sort.set(nil,"name")
g.rosterShown=false
assert(guild.offline.hidden() and guild.sort.hidden(), "Hidden roster still offers list controls")
assert(not guild.notes.hidden(), "Public notes also appear in guild details")
g.rosterShown=true
assert(not guild.offline.hidden() and not guild.sort.hidden())
assert(guild.offline.get() and guild.sort.get()=="name")

party.automatic.set(nil,true)
assert(p.autoOpenConfigured and not p.autoOpen and party.automatic.get())
assert(party.automatic.name:find("manually"))
for _,room in ipairs({guild,party}) do
  room.enabled.set(nil,false)
  assert(room.open.disabled() and room.roster.hidden())
  room.collapse.set(nil,"BOTTOM")
  assert(room.collapse.get()=="BOTTOM")
end
assert(party.history.disabled() and party.raids.hidden() and party.automatic.hidden())
assert(guild.notes.hidden() and guild.offline.hidden() and guild.sort.hidden())
for _,room in ipairs({guild,party}) do
  room.enabled.set(nil,true)
  assert(not room.open.disabled() and not room.roster.hidden())
  assert(room.collapse.get()=="BOTTOM")
end
assert(not party.history.disabled() and not party.raids.hidden() and party.automatic.get())
assert(guild.sort.get()=="name" and guild.offline.get())

local archive,current = {{key="old"}},{key="new"}
character.partyRoomArchive,character.partyRoomHistory = archive,current
assert(party.savingOff.hidden())
assert(party.manageHistory.arg=="disclosure" and party.clearHistory.hidden())
party.manageHistory.func()
assert(not party.remember.hidden() and not party.clearHistory.hidden())
assert(not party.historyHelp.hidden() and party.historyHelp.name:find("/sunder history"))
party.remember.set(nil,false)
assert(not p.remember and not party.history.disabled())
party.manageHistory.func()
assert(party.clearHistory.hidden() and party.historyHelp.hidden())
assert(not party.savingOff.hidden())
assert(character.partyRoomArchive==archive and character.partyRoomHistory==current)
party.manageHistory.func()
assert(party.clearHistory.confirm and party.clearHistory.confirmText:find("character"))
assert(party.clearHistory.arg=="destructive" and party.clearHistory.dialogControl=="SunderAction",
       "Group history deletion must look different from an ordinary action")
party.clearHistory.func()
assert(not character.partyRoomArchive and not character.partyRoomHistory and not p.remember)
""")
