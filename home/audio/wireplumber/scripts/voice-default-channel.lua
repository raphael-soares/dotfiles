-- Playback streams with no chosen target go to the System channel instead of the
-- default device; a target the owner picked (metadata or props) is found earlier.
lutils = require ("linking-utils")
log = Log.open_topic ("s-linking")

local function own (name)
  return name ~= nil and (name:find ("^voice%.") or name:find ("^easyeffects")
    or name:find ("^ee_"))
end

SimpleEventHook {
  name = "linking/voice-default-channel",
  after = { "linking/find-defined-target",
            "linking/find-filter-target",
            "linking/find-media-role-target",
            "linking/find-media-role-sink-target" },
  before = "linking/find-default-target",
  interests = {
    EventInterest {
      Constraint { "event.type", "=", "select-target" },
    },
  },
  execute = function (event)
    local source, om, si, si_props, si_flags, target =
        lutils:unwrap_select_target_event (event)
    if target or si_props ["media.class"] ~= "Stream/Output/Audio"
        or own (si_props ["node.name"]) then
      return
    end
    local system = om:lookup {
      type = "SiLinkable",
      Constraint { "node.name", "=", "voice.system" },
    }
    if system and lutils.canLink (si_props, system) then
      log:info (si, "voice: default channel for " .. tostring (si_props ["node.name"]))
      event:set_data ("target", system)
    end
  end
}:register ()
