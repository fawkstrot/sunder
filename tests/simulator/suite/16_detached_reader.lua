local core = LibStub("AceAddon-3.0"):GetAddon("Sunder")

async_test("Selected and background whispers retain visible transcripts after detaching", function(done)
    local w, ui = core:GetModule("Whispers"), core:GetModule("UIManager")
    local settings, old = w:Settings(), {}
    local changes = {enabled=true, mode="hub", autoSelect=false, soundEnabled=false, showOnIncoming=false}
    for key, value in pairs(changes) do old[key], settings[key] = settings[key], value end
    local wasOpen = w.hub and w.hub:IsShown()
    w:OpenMessages()
    local reader = FCF_OpenTemporaryWindow("WHISPER", "Lira", nil, false)
    local other = FCF_OpenTemporaryWindow("WHISPER", "Rowan", nil, false)
    local function check(frame, text)
        local view = ui:GetSlidingMessageFrame(frame)
        assertTrue(view:IsVisible() and view:GetParent() == ui:GetChatWindow(frame).detachedLayout.container, text)
        -- The animation reserve sits below the message viewport and must not intercept clicks.
        local _, _, _, reserve = view:GetHitRectInsets()
        assertTrue(view.viewport:IsVisible() and view.viewport:GetBottom() >= frame:GetBottom() - 1)
        assertTrue(view.viewport:GetTop() <= frame:GetTop() + 1 and view:GetBottom() + reserve >= frame:GetBottom() - 1)
        for _, row in ipairs(view.state.messages) do
            if row:IsVisible() and row.sunderDisplayText and row.sunderDisplayText:find(text, 1, true) then return end
        end
        error("Missing visible message " .. text)
    end
    C_Timer.After(0, function()
        local ok, failure = pcall(function()
            w:SelectConversation(reader, false)
            reader:AddMessage("Selected line", 1, .55, .86, 251)
            other:AddMessage("Background line", 1, .55, .86, 251)
            w:Place(other, "detached", true)
            assertTrue(w.selected == reader and ui:GetSlidingMessageFrame(reader):IsShown())
            w:Place(reader, "detached", true)
            w:CloseMessages()
        end)
        -- A resize and a queued line render on separate frames. The timer
        -- can expire in one slow frame, before the second OnUpdate runs.
        local watcher, framesLeft = CreateFrame("Frame"), 8
        watcher:SetScript("OnUpdate", function(self)
            local pending = ok and (ui.pendingFrames[ui:GetSlidingMessageFrame(reader)]
                or ui.pendingFrames[ui:GetSlidingMessageFrame(other)])
            if pending and framesLeft > 0 then
                framesLeft = framesLeft - 1
                return
            end
            self:SetScript("OnUpdate", nil)
            self:Hide()
            done(function()
                if ok then
                    ok, failure = pcall(function()
                        assertFalse(pending, "Detached render queues did not drain")
                        check(reader, "Selected line")
                        check(other, "Background line")
                    end)
                end
                FCF_Close(other)
                FCF_Close(reader)
                for key in pairs(changes) do settings[key] = old[key] end
                if wasOpen then w:OpenMessages() end
                assert(ok, failure)
            end)
        end)
    end)
end)
