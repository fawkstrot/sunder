"""Profiles keeps import drafts and destructive actions separate from selection."""

from work.settings_fixture import settings_runtime


def run():
    lua = settings_runtime()
    lua.execute("""
    local args = options.args.profile.args
    local db = core.db
    local active = db.profile
    active.bodyPadding = 13
    assert(args.manage and args.copyfrom.order < args.transfer.order
        and args.transfer.order < args.manage.order and args.manage.order < args.delete.order)
    assert(args.delete.hidden() and args.reset.hidden())
    assert(args.reset.arg == "destructive" and args.transfer.args.replaceProfile.arg == "destructive",
           "Profile overwrite actions need the destructive action treatment")
    assert(args.delete.arg == "nocurrent" and args.copyfrom.arg == "nocurrent",
           "Copy and delete selectors must still exclude the active profile")
    assert(args.transfer.args.importNew.arg ~= "destructive")
    args.manage.func()
    assert(not args.delete.hidden() and not args.reset.hidden())
    local pending = {}
    assert(args.reset.confirm(pending))
    args.manage.func()
    args.reset.func(pending)
    assert(db.profile == active and active.bodyPadding == 13, "Collapsed reset applied an old prompt")

    local fields = args.transfer.args
    local function checkImport(visible)
      for _, key in ipairs({"newProfileName", "importNew", "replaceProfile"}) do
        assert(fields[key].hidden() == not visible, key)
      end
    end
    checkImport(false)
    local encoded = assert(modules.ProfileTransfer:Export({bodyPadding=14}))
    fields.importText.set(nil, encoded)
    checkImport(true)
    local name = "  Raid night  "
    fields.newProfileName.set(nil, name)
    local rebuilt = modules.Config.Pages.profile().args.transfer.args
    assert(rebuilt.importText.get() == encoded and rebuilt.newProfileName.get() == name)
    assert(not rebuilt.importNew.disabled())
    local prompt = {}
    assert(rebuilt.replaceProfile.confirm(prompt))
    assert(type(fields.importText.validate(nil, "bad")) == "string")
    checkImport(false)
    fields.importText.set(nil, encoded)
    rebuilt.replaceProfile.func(prompt)
    assert(active.bodyPadding == 13, "Re-entered payload reused an invalidated confirmation")
    fields.importNew.func()
    assert(db:GetCurrentProfile() == name and db.profile.bodyPadding == 14)
    fields.importText.set(nil, "")
    checkImport(false)
    """)
