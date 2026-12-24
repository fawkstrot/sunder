"""Exercise Whispers preferences through the shared AceConfig registry."""

from work.settings_fixture import settings_runtime


def run():
    lua = settings_runtime()
    lua.execute("""
    local page=options.args.chat.args.whispers.args
    local route,window=page.routing.args,page.visibility.args
    local sounds,history=page.notifications.args,page.display.args
    local cfg=core.db.profile.whispers
    for key,item in pairs(page) do
      assert(item.type~="group" or item.inline, "Unexpected Whispers subpage "..key)
    end
    assert(route.layout.get()=="list" and route.suppress.hidden())
    route.more.func()
    assert(not route.suppress.hidden() and route.suppress.get())
    cfg.mode="inline"
    assert(route.suppress.hidden() and route.suppress.get())
    assert(page.notifications.hidden() and window.minimizedPreviews.hidden())
    cfg.mode="tabs"
    assert(not route.suppress.hidden() and not page.notifications.hidden())
    local applied
    function modules.Whispers:ApplySettings(relocate, key)
      assert(not relocate)
      applied=key
    end
    route.layout.set(nil,"tabs")
    assert(applied=="conversationLayout" and cfg.conversationLayout=="tabs")
    assert(route.layout.get()=="tabs")
    assert(page.workspaces.hidden())
    page.groupsButton.func()
    assert(not page.workspaces.hidden())
    assert(window.minimizedPreviewRows.hidden())
    window.alerts.func()
    assert(not window.minimizedPreviewRows.hidden() and window.minimizedPreviewTime.hidden())
    cfg.minimizedPreviewUntilRead=false
    assert(not window.minimizedPreviewTime.hidden())
    cfg.minimizedPreviews=false
    assert(window.minimizedPreviewTime.hidden() and window.alerts.hidden())
    assert(window.fallback.hidden())
    window.timers.func()
    local timer=window.fallback.args
    assert(not window.fallback.hidden() and timer.status.name():find("dimming"))
    core.db.profile.chatOpacity.windows.messages=false
    assert(timer.status.name():find("kept open"))
    cfg.keepMessagesOpen=false
    assert(timer.status.name():find("timer"))
    cfg.visibility="always"
    assert(timer.holdTime.hidden() and timer.idleWhisperAction.hidden())
    cfg.visibility="timer"
    assert(not timer.holdTime.hidden())
    assert(sounds.customSound.hidden())
    cfg.sound="custom"
    assert(not sounds.customSound.hidden())
    sounds.more.func()
    assert(not sounds.soundCooldown.hidden())
    cfg.soundEnabled=false
    assert(sounds.soundCooldown.hidden() and sounds.customSound.hidden() and sounds.sound.hidden())
    assert(sounds.replaceNativeSound.get())
    assert(history.clear.hidden() and history.clear.confirm)
    assert(history.clear.arg=="destructive" and history.clear.dialogControl=="SunderAction")
    assert(route.closeRead.confirm and route.closeRead.arg~="destructive", "Closing retains transcripts")
    history.more.func()
    assert(not history.clear.hidden())
    cfg.historyLines=180
    history.keepHistory.set(nil,false)
    assert(history.historyLines.hidden() and not history.clear.hidden())
    history.keepHistory.set(nil,true)
    assert(not history.historyLines.hidden() and history.historyLines.get()==180)
    cfg.enabled=false
    assert(route.open.disabled() and window.windowSettings.disabled())
    assert(route.mode.hidden() and page.notifications.hidden() and window.timers.hidden())
    window.collapse.set(nil,"BOTTOM")
    assert(window.collapse.get()=="BOTTOM")
    """)


if __name__ == "__main__":
    run()
