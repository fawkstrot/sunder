local Core, Constants = unpack(select(2, ...))
local News = Core:GetModule("News")

local AceGUI = Core.Libs.AceGUI
local L = function(text) return Core:Localize(text) end

local OPEN_NEWS = Constants.EVENTS.OPEN_NEWS
local ISSUE_URL = "https://github.com/fawkstrot/sunder/issues"

local function setLabelFont(label, size)
  Core:GetModule("Fonts"):ApplyLabel(label, size)
end

local issueFrame
local issueEditBox

function News:ShowIssueLink()
  if issueFrame == nil then
    issueFrame = AceGUI:Create("Frame")
    issueFrame:SetTitle("Sunder: "..L("Report an issue"))
    issueFrame:SetWidth(620)
    issueFrame:SetHeight(150)
    issueFrame:SetStatusText(L("Press Ctrl+C to copy, then close this window."))
    issueFrame:SetCallback("OnClose", function(widget)
      widget:Hide()
    end)
    issueFrame:SetLayout("Fill")

    issueEditBox = AceGUI:Create("EditBox")
    issueEditBox:SetLabel("GitHub Issues")
    issueEditBox:DisableButton(true)
    issueFrame:AddChild(issueEditBox)
    Core:GetModule("Ellesmere"):SkinWindow(issueFrame, {issueEditBox})
  end

  issueEditBox:SetText(ISSUE_URL)
  issueFrame:Show()
  issueEditBox:SetFocus()
  issueEditBox:HighlightText()
end

local CHANGELOG = Core.NewsEntries

-- Build the historical labels only when someone asks for them.
local function createHistoryWindow()
  local labels = {}
  local frame = AceGUI:Create("Frame")
  if _G.SunderNewsFrame == nil then
    table.insert(_G.UISpecialFrames, "SunderNewsFrame")
  end
  _G.SunderNewsFrame = frame.frame
  frame:SetTitle(L("Sunder: Version history"))
  frame:SetWidth(800)
  frame:SetHeight(600)
  frame:SetStatusText(L("Version:").." "..Core.Version)
  frame:SetCallback("OnClose", function(widget) frame:Hide() end)
  frame:SetLayout("Fill")
  frame:Hide()

  local scrollFrame = AceGUI:Create("ScrollFrame")
  scrollFrame:SetLayout("List")
  frame:AddChild(scrollFrame)
  Core:GetModule("Ellesmere"):SkinWindow(frame, {scrollFrame})

  for _, release in ipairs(CHANGELOG) do
    local releaseLabel = AceGUI:Create("Label")
    releaseLabel:SetRelativeWidth(1)
    setLabelFont(releaseLabel, 14)
    labels[#labels + 1] = {releaseLabel, 14}
    releaseLabel:SetText("|cffDFBA69"..release.name.."|r")
    scrollFrame:AddChild(releaseLabel)

    for i, item in ipairs(release.items) do
      local itemLabel = AceGUI:Create("Label")
      itemLabel:SetRelativeWidth(1)
      setLabelFont(itemLabel, 13)
      labels[#labels + 1] = {itemLabel, 13}
      itemLabel.label:SetSpacing(3.2)
      itemLabel.label:SetAlpha(0.95)

      local prefix, suffix = "", ""

      if i == 1 then
        prefix = "\n"
      end

      if i == #release.items then
        suffix = "\n"
      end

      itemLabel:SetText(prefix..item..suffix)
      scrollFrame:AddChild(itemLabel)
    end
  end

  return function ()
    for _, entry in ipairs(labels) do
      setLabelFont(entry[1], entry[2])
    end
    frame:Show()
    scrollFrame:DoLayout()
  end
end

function News:OnEnable()
  local showHistory
  Core:Subscribe(OPEN_NEWS, function ()
    showHistory = showHistory or createHistoryWindow()
    showHistory()
  end)
end
