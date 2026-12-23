local Core, _, Utils = unpack(select(2, ...))
local ChatCopy = Core:GetModule("ChatCopy")
local TP = Core:GetModule("TextProcessing")

local AceGUI = Core.Libs.AceGUI
local L = function(text) return Core:Localize(text) end
local MAX_COPY_BYTES = 60000

-- WoW provides these globals at runtime, so suppress Luacheck's undefined-global warning while localizing them.
-- luacheck: push ignore 113
local DEFAULT_CHAT_FRAME = DEFAULT_CHAT_FRAME
-- luacheck: pop

local copyFrame
local copyTextBox

local function stripChatMarkup(text)
  if _G.canaccessvalue and not _G.canaccessvalue(text) then return "<protected>" end
  if type(text) ~= "string" then
    return nil
  end

  local clean = text
  clean = clean:gsub("|K.-|k", "<protected>")
  clean = clean:gsub("|H.-|h(.-)|h", "%1")
  clean = clean:gsub("|A.-|a", "")
  clean = clean:gsub("|T.-|t", "")
  clean = clean:gsub("|c%x%x%x%x%x%x%x%x", "")
  clean = clean:gsub("|r", "")
  clean = clean:gsub("||", "|")
  return clean
end
ChatCopy.PlainMessageText = stripChatMarkup

local function getSelectedChatFrame()
  return _G.SELECTED_CHAT_FRAME or
    (_G.GeneralDockManager and _G.GeneralDockManager.selected) or
    DEFAULT_CHAT_FRAME
end

ChatCopy.GetFrameLabel = Utils.chatWindowLabel
ChatCopy.GetSelectedFrame = getSelectedChatFrame

local function datedText(chatFrame,index,count,text)
  local receipt=Utils.frameReceipt(chatFrame,index,count,text)
  local prefix=receipt and date("[%Y-%m-%d %H:%M] ",receipt) or ""
  return prefix..text
end

local function readChatFrame(chatFrame)
  local reverseLines = {}
  local bytesUsed = 0
  local limit = tonumber(Core.db.profile.scrollbackLines) or Core.defaults.profile.scrollbackLines
  limit = math.max(1, math.floor(limit))
  local count = chatFrame and chatFrame:GetNumMessages() or 0
  local first = math.max(1, count - limit + 1)

  -- Blizzard's hidden chat frame already retains lightweight history.
  -- Read it newest-first so the copy window remains bounded without cutting old lines.
  for index = count, first, -1 do
    local raw=chatFrame:GetMessageInfo(index)
    local text = stripChatMarkup(raw)
    if text and text ~= "" and not TP:IsMessageBlacklisted(text) then
      if not canaccessvalue or canaccessvalue(raw) then text=stripChatMarkup(datedText(chatFrame,index,count,raw)) end
      local separatorBytes = #reverseLines > 0 and 1 or 0
      if bytesUsed + separatorBytes + #text > MAX_COPY_BYTES then
        break
      end

      reverseLines[#reverseLines + 1] = text
      bytesUsed = bytesUsed + separatorBytes + #text
    end
  end

  if #reverseLines == 0 then
    if count > 0 then
      return L("The newest chat message exceeds Sunder's 60,000-character copy limit.")
    end

    return L("This chat tab has no messages to copy.")
  end

  local lines = {}
  for index = #reverseLines, 1, -1 do
    lines[#lines + 1] = reverseLines[index]
  end

  return table.concat(lines, "\n")
end

local function ensureCopyWindow()
  if copyFrame ~= nil then
    return
  end

  copyFrame = AceGUI:Create("Frame")
  copyFrame:SetWidth(760)
  copyFrame:SetHeight(500)
  copyFrame:SetStatusText(L("Press Ctrl+C to copy, then close this window."))
  copyFrame:SetCallback("OnClose", function(widget)
    widget:Hide()
  end)
  copyFrame:SetLayout("Fill")

  copyTextBox = AceGUI:Create(Core.OptionMultiline or "MultiLineEditBox")
  copyTextBox:SetLabel(L("All text is selected"))
  copyTextBox:DisableButton(true)
  copyFrame:AddChild(copyTextBox)
  Core:GetModule("Ellesmere"):SkinWindow(copyFrame, {copyTextBox})
end

function ChatCopy:ShowWebAddress(address)
  if not self.webFrame then
    local window, box = AceGUI:Create("Frame"), AceGUI:Create("EditBox")
    window:SetTitle(L("Copy web address"))
    window:SetStatusText(L("Press Ctrl+C to copy, then close this window."))
    window:EnableResize(false)
    window:SetWidth(440)
    window:SetHeight(118)
    window:SetLayout("List")
    window:SetCallback("OnClose", function(widget) widget:Hide() end)
    box:DisableButton(true)
    box:SetFullWidth(true)
    window:AddChild(box)
    Core:GetModule("Ellesmere"):SkinWindow(window, {box})
    self.webFrame, self.webBox = window, box
  end
  self.webBox:SetText(address)
  self.webFrame:Show()
  self.webBox:SetFocus()
  self.webBox:HighlightText()
end

function ChatCopy:ShowText(title, text)
  ensureCopyWindow()
  copyFrame:SetTitle(title)
  copyTextBox:SetText(text)
  copyFrame:Show()
  copyTextBox:SetFocus()
  copyTextBox:HighlightText()
end

function ChatCopy:Show(chatFrame)
  chatFrame = chatFrame or getSelectedChatFrame()
  if chatFrame == nil then
    return
  end

  self:ShowText(L("Sunder: Copy chat — ")..self.GetFrameLabel(chatFrame), readChatFrame(chatFrame))
end

-- A page is bounded independently of how much history the player keeps.
local logFrame, logText, older, newer, clear
function ChatCopy:ShowLog(db,requestClear)
  if not logFrame then
    logFrame=AceGUI:Create("Frame")
    logFrame:SetTitle("Conversation history")
    logFrame:SetWidth(680)
    logFrame:SetHeight(480)
    logFrame:SetLayout("Flow")
    logFrame:SetCallback("OnClose",function(widget) widget:Hide() end)
    local function button(label)
      local control=AceGUI:Create("Button")
      control:SetText(label)
      control:SetRelativeWidth(.33)
      logFrame:AddChild(control)
      return control
    end
    older=button("Older")
    newer=button("Newer")
    clear=button("Clear log…")
    logText=AceGUI:Create(Core.OptionMultiline or "MultiLineEditBox")
    logText:SetFullWidth(true)
    logText:SetFullHeight(true)
    logText:DisableButton(true)
    logFrame:AddChild(logText)
    Core:GetModule("Ellesmere"):SkinWindow(logFrame,{logText})
  end
  local function show(last)
    local lines={}
    last=math.min(last,#db.lines)
    local first=math.max(1,last-49)
    for i=first,last do
      local line=db.lines[i]
      local timestamp=line.receivedAt and date("%Y-%m-%d %H:%M:%S",line.receivedAt) or "Date unknown"
      local text=(stripChatMarkup(line[1]) or ""):gsub("|","||")
      local tp=Core:GetModule("TextProcessing",true)
      if tp and tp.ColorPersonNames then text=tp:ColorPersonNames(text,line) end
      lines[#lines+1]=timestamp.."  "..text
    end
    logText:SetText(table.concat(lines,"\n"))
    logText:SetLabel(last==0 and "No saved messages." or first.."–"..last.." of "..#db.lines.." messages")
    older:SetDisabled(first<=1)
    newer:SetDisabled(last>=#db.lines)
    clear:SetDisabled(#db.lines==0)
    older:SetCallback("OnClick",function() show(math.max(0,first-1)) end)
    newer:SetCallback("OnClick",function() show(math.min(#db.lines,last+50)) end)
  end
  clear:SetCallback("OnClick",requestClear)
  logFrame:SetStatusText("Times are local. Clearing requires confirmation.")
  show(#db.lines)
  logFrame:Show()
  return true
end
