-- pfQuest (Shagu, txtsd, Rivi) and pfQuest-turtle (Shagu, Rivi and contributors), the quest helper and its
-- Turtle WoW / Raven database, as a pfUI module for the 1.14 client: see compat114.lua.
pfUI:RegisterModule("pfquest", function ()
  if pfQuest114_off or not pfQuest114_run then return end
  pfQuest114_run()
end)
