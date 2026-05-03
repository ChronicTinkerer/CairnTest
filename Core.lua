--[[
CairnTest: deliberately-tiny addon proving Cairn loads, dispatches events,
and persists data across sessions in real WoW. Uses Cairn.Events,
Cairn.Log, and Cairn.DB so the smoke test surfaces in /cairn log AND
survives a /reload.
]]

local addonName = ...

assert(Cairn, "CairnTest: Cairn umbrella missing. Is the Cairn addon enabled?")
assert(Cairn.Events, "CairnTest: Cairn.Events not loaded. Check Cairn.toc file order.")
assert(Cairn.Log,    "CairnTest: Cairn.Log not loaded. Check Cairn.toc file order.")
assert(Cairn.DB,     "CairnTest: Cairn.DB not loaded. Check Cairn.toc file order.")

local log = Cairn.Log(addonName)
local db  = Cairn.DB.New("CairnTestDB", {
	defaults = {
		profile = { totalLogins = 0, totalEnters = 0, lastSeen = "never" },
		global  = { schemaVersion = 1 },
	},
})

log:Info("loaded; Cairn version %s", Cairn._VERSION or "?")

-- Track received events; counts persist across sessions via Cairn.DB.
local received = {}

Cairn.Events:Subscribe("PLAYER_LOGIN", function()
	received.PLAYER_LOGIN = (received.PLAYER_LOGIN or 0) + 1
	db.profile.totalLogins = (db.profile.totalLogins or 0) + 1
	db.profile.lastSeen = date and date("%Y-%m-%d %H:%M:%S") or "?"
	log:Info("PLAYER_LOGIN fired via Cairn.Events  (total logins this profile: %d)",
		db.profile.totalLogins)
end, addonName)

Cairn.Events:Subscribe("PLAYER_ENTERING_WORLD", function(isLogin, isReload)
	received.PLAYER_ENTERING_WORLD = (received.PLAYER_ENTERING_WORLD or 0) + 1
	db.profile.totalEnters = (db.profile.totalEnters or 0) + 1
	log:Info("PLAYER_ENTERING_WORLD: isLogin=%s isReload=%s  (total enters: %d)",
		tostring(isLogin), tostring(isReload), db.profile.totalEnters)
end, addonName)

-- Slash command for manual inspection.
SLASH_CAIRNTEST1 = "/cairntest"
SlashCmdList["CAIRNTEST"] = function(msg)
	msg = (msg or ""):lower()
	if msg == "unsub" then
		Cairn.Events:UnsubscribeAll(addonName)
		log:Warn("unsubscribed all handlers for %s", addonName)
	elseif msg == "has" then
		log:Info("Has(PLAYER_LOGIN)=%s Has(PLAYER_ENTERING_WORLD)=%s Has(BOGUS)=%s",
			tostring(Cairn.Events:Has("PLAYER_LOGIN")),
			tostring(Cairn.Events:Has("PLAYER_ENTERING_WORLD")),
			tostring(Cairn.Events:Has("BOGUS")))
	elseif msg == "spam" then
		log:Trace("trace example")
		log:Debug("debug example")
		log:Info("info example")
		log:Warn("warn example")
		log:Error("error example")
	elseif msg == "db" then
		log:Info("DB profile: %s   (totalLogins=%d totalEnters=%d lastSeen=%s)",
			db:GetCurrentProfile(),
			db.profile.totalLogins or 0,
			db.profile.totalEnters or 0,
			tostring(db.profile.lastSeen))
		log:Info("All profiles: %s", table.concat(db:GetProfiles(), ", "))
	elseif msg:sub(1, 7) == "profile" then
		local name = msg:match("^profile%s+(.+)$")
		if name then
			db:SetProfile(name)
			log:Warn("switched profile to %q (totalLogins now %d)",
				name, db.profile.totalLogins or 0)
		else
			log:Info("usage: /cairntest profile <name>")
		end
	elseif msg == "reset" then
		db:ResetProfile()
		log:Warn("profile reset to defaults")
	else
		log:Info("Received counts (this session):")
		for event, count in pairs(received) do
			log:Info("  %s: %d", event, count)
		end
		log:Info("Persistent: totalLogins=%d totalEnters=%d (profile=%s)",
			db.profile.totalLogins or 0,
			db.profile.totalEnters or 0,
			db:GetCurrentProfile())
		log:Info("Commands: /cairntest | has | spam | unsub | db | profile <name> | reset")
	end
end
