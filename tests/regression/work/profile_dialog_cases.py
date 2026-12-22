"""Exercise registered profile actions and confirmation lifetimes in Sunder settings."""

from work.settings_fixture import settings_runtime


def run():
    profiles = settings_runtime()
    profiles.execute("""
    local db = core.db
    local profile = options.args.profile
    local args = profile.args
    local transfer = args.transfer.args
    local handler = profile.handler
    local function info(key)
      local path = {"profile", key, handler=handler, options=options}
      local option = args[key]
      if not option then
        path[2], path[3] = "transfer", key
        option = transfer[key]
      end
      path.arg, path.option = option.arg, option
      return path
    end

    local previous = 0
    for _,key in ipairs({"current","choose","new","copyfrom","transfer","manage","delete","reset"}) do
      assert(args[key].order > previous, "Profile action out of order: "..key)
      previous = args[key].order
    end
    assert(args.new.name == "Create profile" and transfer.newProfileName.name == "Name for imported profile")
    assert(args.current.width == "full" and args.current.name(info("current")):match("^Current profile:"))
    assert(args.choose.name == "Switch profile" and args.copyfrom.name == "Copy from")
    assert(args.delete.name == "Delete profile" and args.reset.name == "Reset profile")
    assert(args.delete.hidden() and args.reset.hidden())
    args.manage.func(info("manage"), true)
    for _,key in ipairs({"choose","new","copyfrom","delete"}) do
      assert(args[key].width == "relative" and args[key].relWidth == .49)
    end

    local function checkChoices(empty)
      for _,key in ipairs({"copyfrom","delete"}) do
        local picker, context = args[key], info(key)
        local labels, order = picker.values(context), picker.sorting(context)
        assert(handler[picker.disabled](handler, context) == empty)
        assert(labels[picker.get(context)] == (empty and "No other profiles" or "Select a profile"))
        assert(empty and #order == 0 or not empty and #order == 1 and labels[order[1]] == "Default")
      end
    end
    checkChoices(true)
    local new = args.new
    assert(new.validate(info("new"), "Partly typed") == true)
    assert(db:GetCurrentProfile() == "Default" and not db.profiles["Partly typed"])
    local name = "Width Chat Lock Frame"
    assert(new.validate(info("new"), name) == true)
    handler[new.set](handler, info("new"), name)
    assert(db:GetCurrentProfile() == name)
    db.profile.bodyPadding = 22
    db.profile.windowTitleFont, db.profile.windowTitleFontSize = "Title face", 17
    db.profile.memberListFont, db.profile.memberListFontSize = "Member face", 19
    local exported = assert(modules.ProfileTransfer:Export(db.profile))
    local restored = assert(modules.ProfileTransfer:Import(exported, core.defaults.profile))
    assert(restored.windowTitleFont == "Title face" and restored.windowTitleFontSize == 17)
    assert(restored.memberListFont == "Member face" and restored.memberListFontSize == 19)
    checkChoices(false)
    assert(type(new.validate(info("new"), "Default")) == "string")
    assert(db:GetCurrentProfile() == name and db.profile.bodyPadding == 22)
    assert(new.validate(info("new"), "Another") == true)
    handler[new.set](handler, info("new"), "Another")
    db.profile.bodyPadding = 14

    local copy = info("copyfrom")
    local prompt = args.copyfrom.confirm(copy, name)
    assert(prompt:find(name,1,true) and prompt:find("Another",1,true))
    assert(db.profile.bodyPadding == 14, "Copy ran before confirmation")
    db:SetProfile("Default")
    db.profile.bodyPadding = 18
    args.copyfrom.set(copy, name)
    assert(db.profile.bodyPadding == 18, "Copy followed a profile switch")
    copy = info("copyfrom")
    assert(args.copyfrom.confirm(copy, name))
    args.copyfrom.set(copy, name)
    assert(db.profile.bodyPadding == 22)
    assert(db.profile.windowTitleFontSize == 17 and db.profile.memberListFontSize == 19)

    local reset = info("reset")
    assert(args.reset.confirm(reset):find("Default",1,true) and db.profile.bodyPadding == 22)
    db:SetProfile(name)
    args.reset.func(reset)
    assert(db.profile.bodyPadding == 22, "Reset followed a profile switch")
    reset = info("reset")
    assert(args.reset.confirm(reset))
    args.reset.func(reset)
    assert(db.profile.bodyPadding == 8)
    assert(db.profile.windowTitleFont == "" and db.profile.windowTitleFontSize == 0)
    assert(db.profile.memberListFont == "" and db.profile.memberListFontSize == 0)

    local delete = info("delete")
    assert(args.delete.confirm(delete, "Another"):find("Another",1,true) and db.profiles.Another)
    db:DeleteProfile("Another")
    db:SetProfile("Another")
    db.profile.bodyPadding = 17
    db:SetProfile(name)
    args.delete.set(delete, "Another")
    assert(db.profiles.Another.bodyPadding == 17, "Delete targeted a replacement profile")
    delete = info("delete")
    assert(args.delete.confirm(delete, "Another"))
    args.delete.set(delete, "Another")
    assert(not db.profiles.Another)

    local function paste(width)
      local encoded = assert(modules.ProfileTransfer:Export({frameWidth=width}))
      assert(transfer.importText.validate(info("importText"), encoded) == true)
      transfer.importText.set(info("importText"), encoded)
    end
    paste(1300)
    local replace = transfer.replaceProfile
    local pending = info("replaceProfile")
    transfer.newProfileName.set(nil, "First")
    assert(replace.confirm(pending))
    local before = db.profile.frameWidth
    local parent = {children={}}
    for _, key in ipairs({"importNew","replaceProfile"}) do
      local context = info(key)
      table.insert(parent.children, {
        GetUserDataTable=function() return context end,
        SetDisabled=function(self, value) self.disabled=value end,
      })
    end
    local input = {parent=parent}
    local encoded = assert(modules.ProfileTransfer:Export({frameWidth=1390}))
    local decode = modules.ProfileTransfer.Import
    function modules.ProfileTransfer:Import() error("Decoded before Accept") end
    for _, draft in ipairs({encoded, "", "partial", encoded}) do
      transfer.importText.arg.changed(input,"OnTextChanged",draft)
      assert(transfer.importText.get()==draft and not replace.hidden())
      assert(parent.children[1].disabled and parent.children[2].disabled)
      assert(replace.disabled() and transfer.importNew.disabled())
      transfer.importNew.func()
      assert(not db.profiles.First)
    end
    modules.ProfileTransfer.Import=decode
    replace.func(pending)
    assert(db.profile.frameWidth == before)
    paste(1390)
    parent.children[1].disabled,parent.children[2].disabled=false,false
    transfer.newProfileName.arg.changed(input,"OnTextChanged","Second")
    assert(parent.children[1].disabled and not parent.children[2].disabled)
    assert(transfer.newProfileName.get()=="Second" and transfer.importNew.disabled())
    transfer.importNew.func()
    assert(not db.profiles.First and not db.profiles.Second)
    pending = info("replaceProfile")
    assert(replace.confirm(pending))
    db:SetProfile("Default")
    db:SetProfile(name)
    replace.func(pending)
    assert(replace.disabled() and db.profile.frameWidth==before and transfer.importText.get()==encoded)
    paste(1300)
    local tooLong = string.rep("x",51)
    transfer.newProfileName.set(info("newProfileName"), "Previous")
    assert(not transfer.importNew.disabled(info("importNew")))
    assert(type(transfer.newProfileName.validate(info("newProfileName"), tooLong)) == "string")
    assert(transfer.importNew.disabled(info("importNew")), "Invalid name left the previous name active")
    transfer.newProfileName.set(info("newProfileName"), tooLong)
    assert(transfer.importNew.disabled(info("importNew")))
    transfer.importNew.func(info("importNew"))
    assert(db:GetCurrentProfile() == name)
    pending = info("replaceProfile")
    assert(replace.confirm(pending):find(name,1,true) and db.profile.frameWidth ~= 1300)
    db:SetProfile("Default")
    local width = db.profile.frameWidth
    replace.func(pending)
    assert(db.profile.frameWidth == width, "Replace followed a profile switch")
    assert(replace.disabled())
    paste(1300)
    pending = info("replaceProfile")
    assert(replace.confirm(pending):find("Default",1,true))
    paste(1410)
    replace.func(pending)
    assert(db.profile.frameWidth == width, "Replace used a different import after confirmation")
    pending = info("replaceProfile")
    assert(replace.confirm(pending))
    replace.func(pending)
    assert(db.profile.frameWidth == 1410)
    assert(type(transfer.importText.validate(info("importText"), "invalid")) == "string")
    assert(replace.disabled() and transfer.importNew.disabled(info("importNew")), "Invalid import left stale data")

    local names = {"MAGE","Mage","---Raid","_noLoc","profile:---Raid"}
    for i,label in ipairs(names) do db:SetProfile(label); db.profile.bodyPadding = i end
    db:SetProfile("Default")
    for _,key in ipairs({"choose","copyfrom","delete"}) do
      local picker, context = args[key], info(key)
      local labels, seen = picker.values(context), {}
      for _,id in ipairs(picker.sorting(context)) do
        assert(not seen[id], "Duplicate profile "..id)
        seen[id] = true
      end
      for _,label in ipairs(names) do
        assert(seen[label] and labels[label] == label, "Missing or renamed profile "..label)
      end
    end
    local choose = args.choose
    for _,label in ipairs(names) do
      handler[choose.set](handler, info("choose"), label)
      assert(db:GetCurrentProfile() == label)
      local current = handler[choose.get](handler, info("choose"))
      assert(choose.values(info("choose"))[current] == label)
    end
    db:SetProfile("Default")
    copy = info("copyfrom")
    assert(args.copyfrom.confirm(copy, "---Raid"):find("'---Raid'",1,true))
    args.copyfrom.set(copy, "---Raid")
    assert(db.profile.bodyPadding == 3)
    delete = info("delete")
    assert(args.delete.confirm(delete, "_noLoc"):find("_noLoc",1,true))
    args.delete.set(delete, "_noLoc")
    assert(not db.profiles._noLoc and db.profiles["---Raid"] and db.profiles["profile:---Raid"])
    """)
    profiles.execute("""
    local reset = options.args.chat.args.visibility.args.reset
    local display = options.args.chat.args.whispers.args.display.args
    display.more.func(nil,true)
    local clear = display.clear
    local db = core.db
    local opacity = {"chat","visibility","reset",option=reset}
    local history = {"chat","whispers","display","clear",option=clear}
    assert(reset.confirm(opacity) and clear.confirm(history))
    db:SetProfile("Other")
    local archive = {retained=true}
    db.char.whisperArchive = archive
    db.profile.keepWhisperTabs = true
    db.profile.chatOpacity.activeOpacity = .6
    reset.func(opacity)
    clear.func(history)
    assert(db.profile.chatOpacity.activeOpacity == .6, "Opacity reset followed a profile switch")
    assert(db.char.whisperArchive == archive and db.profile.keepWhisperTabs, "History clear followed a switch")
    db:SetProfile("Default")
    db.profile.chatOpacity.activeOpacity = .63
    reset.func(opacity)
    clear.func(history)
    assert(db.profile.chatOpacity.activeOpacity == .63 and db.char.whisperArchive == archive,
      "Rejected confirmation could be replayed on return")
    db:SetProfile("Other")
    local accepted = {"chat","whispers","display","clear",option=clear}
    assert(clear.confirm(accepted))
    clear.func(accepted)
    assert(not db.char.whisperArchive and not db.profile.keepWhisperTabs)
    db.char.whisperArchive = archive
    clear.func(accepted)
    assert(db.char.whisperArchive == archive, "A stale confirmation could run twice")
    """)
