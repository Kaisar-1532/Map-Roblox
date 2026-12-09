local settings = {}

Piano = script.Parent
Box = Piano.Keys.KeyBox

--EDIT BELOW----------------------------------------------------------------------
settings.PianoSoundRange = 56

settings.KeyAesthetics = true

settings.PianoSounds = {
"256420061", --C/C#
"256420163", --D/D#
"256420208", --E/F
"256420391", --F#/G
"256420542", --G#/A
"256420617", --A#/B
}

-- Each note takes up exactly 8 seconds in audio. i.e C2 lasts 8 secs, C2# lasts 8 secs, C3 lasts 8 secs, C3# lasts 8 secs etc. for each audio
-- These are the IDs of the piano sounds.

settings.SoundSource = Box

settings.CameraCFrame = CFrame.new(
(Box.CFrame * CFrame.new(-7, 4, 4)).p, -- +z is towards player
(Box.CFrame * CFrame.new(0, 0, 0)).p
)

settings.IsCustom = true;
-- ^ Change this to alter the sounds to some extent! May sound bad with some sound sets!
-- Sounds different with every sound set, try it out!
-----------------------------------------------------------------------------------

return settings

