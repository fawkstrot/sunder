"""Keep a real Guild room open alongside Party, without replaying Guild tests."""
from work.guild_fixture import lua, root

exec(open("work/edit_settings_fixture.py", encoding="utf-8").read())
lua.execute("""
ChatFrame1=conversation("ChatFrame1","General","SAY")
ChatFrame1.id=1;ChatFrame1.isTemporary=false
bodyGeneral=ChatFrame1
SELECTED_CHAT_FRAME=ChatFrame1
C_Timer.NewTicker=function(_,callback)return {fn=callback,Cancel=function(self)self.cancelled=true end}end
EllesmereUI={RegisterUnlockElements=function()end,UnregisterUnlockElement=function()end,
 RegisterUnlockModeListener=function()end,GetPluginModuleKey=function(id,key)return "plugin:"..id..":"..key end}
""")
