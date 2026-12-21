-- Blizzard Entertainment, Forever 1.60.1.70959, ChatFrameEditBox.lua (SendText excerpt).
function ChatFrameEditBoxBaseMixin:SendText(addHistory)
	self:ParseText(1);
	self:OnPreSendText();  -- Intentionally sequenced after ParseText and before GetText.
	local type = self:GetChatType();
	local text = self:GetText();
	if ( strfind(text, "%s*[^%s]+") ) then
		text = ChatFrameUtil.SubstituteChatMessageBeforeSend(text);
		--BN_WHISPER FIXME
		if ( type == "WHISPER") then
			local target = self:GetTellTarget();
			ChatFrameUtil.SetLastToldTarget(target, type);
			C_ChatInfo.SendChatMessage(text, type, self.languageID, target);
		elseif ( type == "BN_WHISPER" ) then
			local target = self:GetTellTarget();
			local bnetIDAccount = BNet_GetBNetIDAccount(target);
			if ( bnetIDAccount ) then
				ChatFrameUtil.SetLastToldTarget(target, type);
				C_BattleNet.SendWhisper(bnetIDAccount, text);
			else
				ChatFrameUtil.DisplaySystemMessageInPrimary(format(BN_UNABLE_TO_RESOLVE_NAME, target));
			end
		elseif ( type == "CHANNEL") then
			C_ChatInfo.SendChatMessage(text, type, self.languageID, self:GetChannelTarget());
		else
			C_ChatInfo.SendChatMessage(text, type, self.languageID);
		end
		if ( addHistory ) then
			self:AddHistory();
		end
	end
end
