-- LocalScript: taruh di StarterPlayer > StarterPlayerScripts. Beri nama "LocalScript_Piano".
-- (hapus LocalScript piano yang lama supaya tidak ada dua)
-- PERBAIKAN BARU:
--  1) Kurva volume logaritmik agar Volume 10% benar-benar pelan dan nyaman di PC/HP.
--  2) Batas jarak suara (radius 52 stud) untuk user biasa: terdengar sampai area api unggun saja.
--  3) Semua fitur piano asli (6 instrumen, 10/25/61/88 tuts, LCD, keyboard PC, kalibrasi) tetap utuh.
 
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local ContentProvider = game:GetService("ContentProvider")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
 
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
 
-- ===== PENGATURAN SUARA & RADIUS API UNGGUN =====
local GRAND  = {{nada = 72, id = "rbxassetid://120834417107803"}}
local BRIGHT = {{nada = 60, id = "rbxassetid://127203323405686"}}
local SOFT   = {{nada = 60, id = "rbxassetid://118413133378461"}}
 
-- Penguat seimbang agar 10% tidak meledak keras
local INSTRUMEN = {
{nama = "Grand Piano", sampel = GRAND, volume = 0.85, tahan = 7,
efek = {{"Reverb", {DecayTime = 2.5, WetLevel = -14, DryLevel = 0}}}},
 
{nama = "Bright Piano", sampel = BRIGHT, volume = 1.65, tahan = 5},
 
{nama = "Soft Piano", sampel = SOFT, volume = 2.05, tahan = 6},
 
{nama = "Electric Piano", sampel = GRAND, volume = 1.25, tahan = 5,
eq = {4, 0, -4},
efek = {
{"Tremolo", {Frequency = 5, Depth = 0.35}},
{"Chorus", {Rate = 0.8, Depth = 0.3, Mix = 0.5}},
}},
 
{nama = "Music Box", sampel = BRIGHT, volume = 1.85, tahan = 2.5, kali = 2,
eq = {-15, 0, 6},
efek = {{"Reverb", {DecayTime = 1.5, WetLevel = -10, DryLevel = 0}}}},
 
{nama = "Harpsichord", sampel = BRIGHT, volume = 1.55, tahan = 1.5, pudar = 1.2,
eq = {-10, 2, 8},
efek = {{"Distortion", {Level = 0.15}}}},
}
 
local JUMLAH_SUARA = 24
local PIANO_POS_DEFAULT = Vector3.new(0, 1.6, 47) -- Dek piano (0, 47) -> Api unggun (30, 24) ~37.8 stud, cincin luar ~48 stud
local RADIUS_PENUH = 14
local RADIUS_MAKS_API_UNGGUN = 52
 
local PILIHAN_TUTS = {
{jumlah = 10, awal = 60},
{jumlah = 25, awal = 48},
{jumlah = 61, awal = 36},
{jumlah = 88, awal = 21},
}
 
local HITAM = {[1] = true, [3] = true, [6] = true, [8] = true, [10] = true}
local WARNA_TEKAN = Color3.fromRGB(120, 190, 255)
local BATAS_TAHAN_TUTS = 8
 
local TOMBOL_PUTIH = "1234567890qwertyuiopasdfghjklzxcvbnm"
local MIDI_AWAL_KEYBOARD = 36
local NAMA_ANGKA = {"One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine", "Zero"}
local DERAJAT = {0, 2, 4, 5, 7, 9, 11}
local NAMA_NOT = {"C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"}
local function namaNot(midi, denganOktaf)
    local n = NAMA_NOT[midi % 12 + 1]
    if denganOktaf then
        n = n .. (math.floor(midi / 12) - 1)
    end
    return n
end
local ADA_HITAM = {[0] = true, [1] = true, [3] = true, [4] = true, [5] = true}
 
local petaKeyboard = {}
for i = 1, #TOMBOL_PUTIH do
    local ch = TOMBOL_PUTIH:sub(i, i)
    local nama
    if ch:match("%d") then
        local d = tonumber(ch)
        nama = NAMA_ANGKA[d == 0 and 10 or d]
    else
        nama = ch:upper()
    end
    petaKeyboard[Enum.KeyCode[nama]] = i - 1
end
 
local ADA_KEYBOARD = true
local TOMBOL_CTRL_RENDAH = "1234567890qwert"
local TOMBOL_CTRL_TINGGI = "yuiopasdfghj"
local MIDI_CTRL_RENDAH = 21
local MIDI_CTRL_TINGGI = 97
 
local labelKeyboard = {}
for i = 1, #TOMBOL_PUTIH do
    local idx = i - 1
    local huruf = TOMBOL_PUTIH:sub(i, i)
    local midi = MIDI_AWAL_KEYBOARD + 12 * math.floor(idx / 7) + DERAJAT[idx % 7 + 1]
    labelKeyboard[midi] = {teks = huruf, ctrl = false}
    if ADA_HITAM[idx % 7] then
        labelKeyboard[midi + 1] = {teks = huruf:upper(), ctrl = false}
    end
end
for i = 1, #TOMBOL_CTRL_RENDAH do
    labelKeyboard[MIDI_CTRL_RENDAH + i - 1] = {teks = TOMBOL_CTRL_RENDAH:sub(i, i), ctrl = true}
end
for i = 1, #TOMBOL_CTRL_TINGGI do
    labelKeyboard[MIDI_CTRL_TINGGI + i - 1] = {teks = TOMBOL_CTRL_TINGGI:sub(i, i), ctrl = true}
end
 
-- Status
local modeTuts = 3
local modeSuara = 1
local transpos = 0
local volumeLevel = 5 -- default 50% yang seimbang
local papan = nil
local putih = 0
local tampak = 8
local geser = 0
local maksGeser = 0
local kirim = nil
local bangunPapan
 
local kal = {}
local pegang = {}
local hitung = {}
local kolam = {}
local grup = {}
local aktif = {}
local loopConn = nil
 
local tutsPutih = {}
local tutsHitam = {}
local tutsMidi = {}
 
-- Kurva volume logaritmik/pangkat + redaman jarak sampai api unggun
local function posisiPianoDunia()
    local pemandangan = workspace:FindFirstChild("Pemandangan")
    local attr = pemandangan and pemandangan:GetAttribute("PianoPos")
    if typeof(attr) == "Vector3" then
        return attr + Vector3.new(0, 1.6, 0)
    end
    return PIANO_POS_DEFAULT
end
 
local function sedangDudukDiPiano()
    local char = player.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local seat = hum and hum.SeatPart
    return seat ~= nil and seat.Name == "BangkuPiano"
end
 
local function hitungVolumeEfektif(dariPemainLain)
    if volumeLevel <= 0 then
        return 0
    end
    -- Kurva pangkat 2.3 membuat 10% (level 1) benar-benar lembut, bukan 10% linear yang masih keras
    local norm = volumeLevel / 10
    local kurva = (norm ^ 2.3) * 0.42
    
    if not dariPemainLain or sedangDudukDiPiano() then
        return kurva
    end
    
    -- Untuk pendengar biasa: batasi suara piano hanya sampai area api unggun (~52 stud)
    local char = player.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local posPendengar = root and root.Position or (workspace.CurrentCamera and workspace.CurrentCamera.CFrame.Position)
    if not posPendengar then
        return 0
    end
    
    local jarak = (posPendengar - posisiPianoDunia()).Magnitude
    if jarak >= RADIUS_MAKS_API_UNGGUN then
        return 0
    elseif jarak <= RADIUS_PENUH then
        return kurva
    end
    local t = (jarak - RADIUS_PENUH) / (RADIUS_MAKS_API_UNGGUN - RADIUS_PENUH)
    return kurva * ((1 - t) ^ 1.8)
end
 
-- Muat semua sampel lebih dulu
local daftarMuat = {}
local sudahDimuat = {}
for _, inst in ipairs(INSTRUMEN) do
    for _, sm in ipairs(inst.sampel) do
        if not sudahDimuat[sm.id] then
            sudahDimuat[sm.id] = true
            local s = Instance.new("Sound")
            s.SoundId = sm.id
            s.Parent = SoundService
            table.insert(daftarMuat, s)
        end
    end
end
task.spawn(function()
    pcall(function()
        ContentProvider:PreloadAsync(daftarMuat)
    end)
end)
 
local function pilihSampel(inst, midi)
    local terbaik = inst.sampel[1]
    for _, s in ipairs(inst.sampel) do
        if math.abs(s.nada - midi) < math.abs(terbaik.nada - midi) then
            terbaik = s
        end
    end
    return terbaik
end
 
local function ambilGrup(indeks)
    local g = grup[indeks]
    if g then
        return g
    end
    local inst = INSTRUMEN[indeks]
    g = Instance.new("SoundGroup")
    g.Name = "Piano_" .. indeks
    g.Volume = inst.volume or 1
    if inst.eq then
        local e = Instance.new("EqualizerSoundEffect")
        e.LowGain = inst.eq[1]
        e.MidGain = inst.eq[2]
        e.HighGain = inst.eq[3]
        e.Parent = g
    end
    if inst.efek then
        for _, ef in ipairs(inst.efek) do
            local ok, fx = pcall(Instance.new, ef[1] .. "SoundEffect")
            if ok and fx then
                for prop, nilai in pairs(ef[2]) do
                    pcall(function()
                        fx[prop] = nilai
                    end)
                end
                fx.Parent = g
            end
        end
    end
    g.Parent = SoundService
    grup[indeks] = g
    return g
end
 
local function buatSuara(inst, g)
    local s = Instance.new("Sound")
    s.SoundId = inst.sampel[1].id
    s.Volume = 0
    s.SoundGroup = g
    s.Parent = SoundService
    return {s = s, aktif = false, dalamDaftar = false, mulai = 0, tahan = 6, vol = 0}
end
 
local function bangunKolam(indeks)
    if kolam[indeks] then
        return kolam[indeks]
    end
    local inst = INSTRUMEN[indeks]
    local g = ambilGrup(indeks)
    local k = {suara = {}, berikut = 1}
    for i = 1, JUMLAH_SUARA do
        k.suara[i] = buatSuara(inst, g)
    end
    kolam[indeks] = k
    return k
end
 
task.spawn(function()
    bangunKolam(modeSuara)
    for i = 1, #INSTRUMEN do
        task.wait(0.2)
        bangunKolam(i)
    end
end)
 
local function lepasId(id)
    local d = pegang[id]
    if not d then
        return
    end
    pegang[id] = nil
    local k = d.k
    local sisa = (hitung[k] or 1) - 1
    if sisa <= 0 then
        hitung[k] = nil
        if k.Parent then
            k.BackgroundColor3 = d.warna
        end
    else
        hitung[k] = sisa
    end
end
 
local function lepasSemua()
    for id in pairs(pegang) do
        lepasId(id)
    end
    pegang = {}
    hitung = {}
end
 
local function perbarui()
    local sekarang = os.clock()
    local i = 1
    while i <= #aktif do
        local v = aktif[i]
        local umur = sekarang - v.mulai
        local selesai = false
        if v.pudar then
            if umur >= v.pudar then
                selesai = true
            else
                v.s.Volume = v.vol * (1 - umur / v.pudar)
            end
        else
            local sisa = umur - v.tahan
            if sisa >= 0.5 then
                selesai = true
            elseif sisa > 0 then
                v.s.Volume = v.vol * (1 - sisa / 0.5)
            end
        end
        if selesai then
            v.s:Stop()
            v.s.Volume = 0
            v.aktif = false
            v.dalamDaftar = false
            table.remove(aktif, i)
        else
            i += 1
        end
    end
    
    for id, d in pairs(pegang) do
        if sekarang - d.mulai > BATAS_TAHAN_TUTS then
            lepasId(id)
        end
    end
    
    if #aktif == 0 and next(pegang) == nil and loopConn then
        loopConn:Disconnect()
        loopConn = nil
    end
end
 
local function mulaiLoop()
    if not loopConn then
        loopConn = RunService.Heartbeat:Connect(perbarui)
    end
end
 
local function bunyi(indeks, midi, dariPemainLain)
    local volEfektif = hitungVolumeEfektif(dariPemainLain)
    if volEfektif <= 0.0001 then
        return -- di luar radius api unggun atau volume 0%
    end
    local inst = INSTRUMEN[indeks]
    if not inst then
        return
    end
    local k = kolam[indeks] or bangunKolam(indeks)
    local sampel = pilihSampel(inst, midi)
    local sekarang = os.clock()
    
    local n = #k.suara
    local pilih = k.berikut
    for j = 0, n - 1 do
        local idx = (k.berikut - 1 + j) % n + 1
        if not k.suara[idx].aktif then
            pilih = idx
            break
        end
    end
    k.berikut = pilih % n + 1
    
    local v = k.suara[pilih]
    local s = v.s
    if s.SoundId ~= sampel.id then
        s.SoundId = sampel.id
    end
    local nadaAsli = sampel.nada - (kal[indeks] or 0)
    v.vol = volEfektif
    s.Volume = v.vol
    s.PlaybackSpeed = math.clamp(2 ^ ((midi - nadaAsli) / 12) * (inst.kali or 1), 0.05, 16)
    s.TimePosition = 0
    if not s.Playing then
        s:Play()
    end
    v.mulai = sekarang
    v.tahan = inst.tahan or 6
    v.pudar = inst.pudar
    v.aktif = true
    if not v.dalamDaftar then
        v.dalamDaftar = true
        table.insert(aktif, v)
    end
    mulaiLoop()
end
 
-- Pembantu tampilan
local function sudut(obj, r)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, r)
    c.Parent = obj
end
 
local function buatTeks(kelas, parent, isi, px, py, sx, sy)
    local o = Instance.new(kelas)
    o.Text = isi
    o.Position = UDim2.new(px, 0, py, 0)
    o.Size = UDim2.new(sx, 0, sy, 0)
    o.BackgroundTransparency = 1
    o.TextColor3 = Color3.new(1, 1, 1)
    o.Font = Enum.Font.GothamBold
    o.TextScaled = true
    o.BorderSizePixel = 0
    o.Parent = parent
    local batas = Instance.new("UITextSizeConstraint")
    batas.MaxTextSize = 22
    batas.MinTextSize = 8
    batas.Parent = o
    return o
end
 
local function tombol(parent, isi, px, py, sx, sy)
    local b = buatTeks("TextButton", parent, isi, px, py, sx, sy)
    b.BackgroundTransparency = 0
    b.BackgroundColor3 = Color3.fromRGB(55, 55, 62)
    b.AutoButtonColor = true
    sudut(b, 8)
    return b
end
 
-- Susun layar
local lama = playerGui:FindFirstChild("PianoGui")
if lama then
    lama:Destroy()
end
 
local gui = Instance.new("ScreenGui")
gui.Name = "PianoGui"
gui.ResetOnSpawn = false
gui.DisplayOrder = 5
gui.Parent = playerGui
 
local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.AnchorPoint = Vector2.new(0.5, 1)
panel.Position = UDim2.new(0.5, 0, 1, -4)
panel.Size = UDim2.new(0.96, 0, 0.62, 0)
panel.BackgroundColor3 = Color3.fromRGB(18, 18, 22)
panel.BorderSizePixel = 0
panel.Visible = false
panel.Active = true
panel.Parent = gui
sudut(panel, 14)
 
local bingkai = Instance.new("Frame")
bingkai.Position = UDim2.new(0.34, 0, 0.06, 0)
bingkai.Size = UDim2.new(0.32, 0, 0.4, 0)
bingkai.BackgroundColor3 = Color3.fromRGB(60, 60, 66)
bingkai.BorderSizePixel = 0
bingkai.Parent = panel
sudut(bingkai, 10)
 
local lcd = Instance.new("TextLabel")
lcd.Position = UDim2.new(0.04, 0, 0.08, 0)
lcd.Size = UDim2.new(0.92, 0, 0.84, 0)
lcd.BackgroundColor3 = Color3.fromRGB(30, 144, 255)
lcd.TextColor3 = Color3.new(1, 1, 1)
lcd.Font = Enum.Font.Code
lcd.TextScaled = true
lcd.BorderSizePixel = 0
lcd.Parent = bingkai
sudut(lcd, 6)
local batasLcd = Instance.new("UITextSizeConstraint")
batasLcd.MaxTextSize = 26
batasLcd.MinTextSize = 8
batasLcd.Parent = lcd
 
local function perbaruiLcd()
    local tanda = (transpos > 0) and "+" or ""
    local kk = kal[modeSuara] or 0
    local tandaK = (kk > 0) and "+" or ""
    local gelarPianis = (tostring(player:GetAttribute("SubTitle") or "") == "Pianis") and "  [Pianis]" or ""
    lcd.Text = INSTRUMEN[modeSuara].nama .. gelarPianis
    .. "\nTransposisi: " .. tanda .. transpos
    .. "\nVolume: " .. (volumeLevel * 10) .. "% (Radius Api Unggun)"
    .. "\nTuts: " .. PILIHAN_TUTS[modeTuts].jumlah
    .. "\nKalibrasi: " .. tandaK .. kk
end
 
local function kelompok(x, judul, t1, t2)
    local l = buatTeks("TextLabel", panel, judul, x, 0.04, 0.145, 0.1)
    l.TextColor3 = Color3.fromRGB(190, 190, 200)
    local b1 = tombol(panel, t1, x, 0.15, 0.068, 0.2)
    local b2 = tombol(panel, t2, x + 0.077, 0.15, 0.068, 0.2)
    return b1, b2
end
 
local suaraKiri, suaraKanan = kelompok(0.02, "SUARA", "<", ">")
local tutsKiri, tutsKanan = kelompok(0.175, "TUTS", "<", ">")
local volKurang, volTambah = kelompok(0.68, "VOLUME", "-", "+")
local trKurang, trTambah = kelompok(0.835, "TRANSPOSISI", "-", "+")
 
local berdiri = tombol(panel, "BERDIRI", 0.02, 0.37, 0.14, 0.1)
local nadaTurun = tombol(panel, "NADA-", 0.17, 0.37, 0.073, 0.1)
local nadaNaik = tombol(panel, "NADA+", 0.248, 0.37, 0.073, 0.1)
local reset = tombol(panel, "RESET", 0.68, 0.37, 0.3, 0.1)
 
suaraKiri.Activated:Connect(function()
    modeSuara = (modeSuara - 2) % #INSTRUMEN + 1
    perbaruiLcd()
end)
suaraKanan.Activated:Connect(function()
    modeSuara = modeSuara % #INSTRUMEN + 1
    perbaruiLcd()
end)
tutsKiri.Activated:Connect(function()
    modeTuts = (modeTuts - 2) % #PILIHAN_TUTS + 1
    bangunPapan()
end)
tutsKanan.Activated:Connect(function()
    modeTuts = modeTuts % #PILIHAN_TUTS + 1
    bangunPapan()
end)
volKurang.Activated:Connect(function()
    volumeLevel = math.clamp(volumeLevel - 1, 0, 10)
    perbaruiLcd()
end)
volTambah.Activated:Connect(function()
    volumeLevel = math.clamp(volumeLevel + 1, 0, 10)
    perbaruiLcd()
end)
trKurang.Activated:Connect(function()
    transpos = math.clamp(transpos - 1, -12, 12)
    perbaruiLcd()
end)
trTambah.Activated:Connect(function()
    transpos = math.clamp(transpos + 1, -12, 12)
    perbaruiLcd()
end)
nadaTurun.Activated:Connect(function()
    kal[modeSuara] = math.clamp((kal[modeSuara] or 0) - 1, -48, 48)
    perbaruiLcd()
end)
nadaNaik.Activated:Connect(function()
    kal[modeSuara] = math.clamp((kal[modeSuara] or 0) + 1, -48, 48)
    perbaruiLcd()
end)
reset.Activated:Connect(function()
    transpos = 0
    volumeLevel = 5
    perbaruiLcd()
end)
berdiri.Activated:Connect(function()
    local char = player.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hum then
        hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
        hum.Sit = false
        hum.Jump = true
    end
end)
 
local petunjuk = buatTeks("TextLabel", panel, "PC: tekan huruf/angka di tuts  •  tuts hitam = tahan SHIFT + tombol  •  garis bawah = tahan CTRL", 0.325, 0.463, 0.35, 0.035)
petunjuk.TextColor3 = Color3.fromRGB(190, 190, 200)
petunjuk.Font = Enum.Font.Gotham
petunjuk.ZIndex = 2
petunjuk.Visible = ADA_KEYBOARD
 
local viewport = Instance.new("Frame")
viewport.Position = UDim2.new(0.01, 0, 0.5, 0)
viewport.Size = UDim2.new(0.98, 0, 0.46, 0)
viewport.BackgroundTransparency = 1
viewport.ClipsDescendants = true
viewport.Active = true
viewport.Parent = panel
 
local kiri = tombol(panel, "<", 0.005, 0.5, 0.04, 0.46)
local kanan = tombol(panel, ">", 0.955, 0.5, 0.04, 0.46)
 
local function tekan(midi)
    local nada = math.clamp(midi + transpos, 21, 108)
    bunyi(modeSuara, nada, false)
    if kirim then
        kirim:FireServer(nada, modeSuara)
    end
end
 
local function tekanTuts(id, tuts)
    if pegang[id] then
        return
    end
    pegang[id] = {k = tuts.k, warna = tuts.warna, mulai = os.clock(), tuts = tuts}
    hitung[tuts.k] = (hitung[tuts.k] or 0) + 1
    tuts.k.BackgroundColor3 = WARNA_TEKAN
    tekan(tuts.midi)
    mulaiLoop()
end
 
local function buatTutsGui(midi, hitam, indeks)
    local k = Instance.new("TextLabel")
    k.Text = ""
    k.BorderSizePixel = 0
    local warna
    if hitam then
        warna = Color3.fromRGB(25, 25, 25)
        k.AnchorPoint = Vector2.new(0.5, 0)
        k.Position = UDim2.new(indeks / putih, 0, 0, 0)
        k.Size = UDim2.new(0.62 / putih, 0, 0.62, 0)
        k.ZIndex = 2
    else
        warna = Color3.fromRGB(245, 245, 245)
        k.Position = UDim2.new(indeks / putih, 1, 0, 0)
        k.Size = UDim2.new(1 / putih, -2, 1, 0)
    end
    local info = ADA_KEYBOARD and labelKeyboard[midi]
    
    -- Tampilkan label nada HANYA untuk C (hapus D E F G A B dan simbol tuts hitam C#/D#/F#/G#/A#)
    if not hitam and midi % 12 == 0 then
        local nm = Instance.new("TextLabel")
        nm.Name = "NamaNot"
        nm.BackgroundTransparency = 1
        nm.AnchorPoint = Vector2.new(0.5, 1)
        nm.Position = UDim2.new(0.5, 0, 1, info and -24 or -6)
        nm.Size = UDim2.new(1, 0, 0, 13)
        nm.Text = namaNot(midi, true)
        nm.TextScaled = true
        nm.Font = Enum.Font.GothamBold
        nm.TextColor3 = Color3.fromRGB(30, 110, 210)
        nm.Parent = k
        local bn = Instance.new("UITextSizeConstraint")
        bn.MaxTextSize = 12
        bn.MinTextSize = 4
        bn.Parent = nm
    end
    
    if info then
        local lb = Instance.new("TextLabel")
        lb.Name = "Huruf"
        lb.BackgroundTransparency = 1
        lb.AnchorPoint = Vector2.new(0.5, 1)
        lb.Position = UDim2.new(0.5, 0, 1, -4)
        lb.Size = UDim2.new(1, 0, 0, 18)
        lb.RichText = info.ctrl
        lb.Text = info.ctrl and ("<u>" .. info.teks .. "</u>") or info.teks
        lb.TextScaled = true
        lb.Font = Enum.Font.GothamBold
        lb.TextColor3 = hitam and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(35, 35, 40)
        lb.Parent = k
        local bt = Instance.new("UITextSizeConstraint")
        bt.MaxTextSize = hitam and 14 or 17
        bt.MinTextSize = 6
        bt.Parent = lb
    end
    k.BackgroundColor3 = warna
    sudut(k, 4)
    k.Parent = papan
    
    local data = {k = k, midi = midi, warna = warna, indeks = indeks}
    if hitam then
        table.insert(tutsHitam, data)
    else
        tutsPutih[indeks] = data
    end
    tutsMidi[midi] = data
end
 
local function cariTuts(px, py)
    if not papan or not panel.Visible then
        return nil
    end
    local vp, vs = viewport.AbsolutePosition, viewport.AbsoluteSize
    if px < vp.X or px > vp.X + vs.X or py < vp.Y or py > vp.Y + vs.Y then
        return nil
    end
    local ap, as = papan.AbsolutePosition, papan.AbsoluteSize
    if as.X <= 0 or as.Y <= 0 then
        return nil
    end
    local rx = (px - ap.X) / as.X * putih
    local ry = (py - ap.Y) / as.Y
    if rx < 0 or rx >= putih then
        return nil
    end
    if ry < 0.62 then
        for _, h in ipairs(tutsHitam) do
            if math.abs(rx - h.indeks) <= 0.31 then
                return h
            end
        end
    end
    return tutsPutih[math.floor(rx)]
end
 
local terakhirSentuh = 0
UserInputService.InputBegan:Connect(function(input)
    local tipe = input.UserInputType
    if tipe == Enum.UserInputType.Touch then
        terakhirSentuh = os.clock()
        local tuts = cariTuts(input.Position.X, input.Position.Y)
        if tuts then
            tekanTuts(input, tuts)
        end
    elseif tipe == Enum.UserInputType.MouseButton1 then
        if os.clock() - terakhirSentuh < 0.3 then
            return
        end
        local tuts = cariTuts(input.Position.X, input.Position.Y)
        if tuts then
            tekanTuts("mouse", tuts)
        end
    end
end)
 
UserInputService.InputEnded:Connect(function(input)
    local tipe = input.UserInputType
    if tipe == Enum.UserInputType.Touch then
        lepasId(input)
    elseif tipe == Enum.UserInputType.MouseButton1 then
        lepasId("mouse")
    end
end)
 
UserInputService.InputChanged:Connect(function(input)
    local tipe = input.UserInputType
    local id
    if tipe == Enum.UserInputType.Touch then
        id = input
    elseif tipe == Enum.UserInputType.MouseMovement then
        id = "mouse"
    else
        return
    end
    local d = pegang[id]
    if not d then
        return
    end
    local tuts = cariTuts(input.Position.X, input.Position.Y)
    if tuts and tuts ~= d.tuts then
        lepasId(id)
        tekanTuts(id, tuts)
    end
end)
 
local function midiKeyboard(kode)
    local idx = petaKeyboard[kode]
    if not idx then
        return nil
    end
    if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.RightControl) then
        local huruf = TOMBOL_PUTIH:sub(idx + 1, idx + 1)
        local r = TOMBOL_CTRL_RENDAH:find(huruf, 1, true)
        if r then
            return MIDI_CTRL_RENDAH + r - 1
        end
        local t = TOMBOL_CTRL_TINGGI:find(huruf, 1, true)
        if t then
            return MIDI_CTRL_TINGGI + t - 1
        end
        return nil
    end
    local geserShift = UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or UserInputService:IsKeyDown(Enum.KeyCode.RightShift)
    local okt = math.floor(idx / 7)
    local der = idx % 7
    local midi = MIDI_AWAL_KEYBOARD + 12 * okt + DERAJAT[der + 1]
    if geserShift then
        if not ADA_HITAM[der] then
            return nil
        end
        midi += 1
    end
    return midi
end
 
local daftarKode = {}
for kode in pairs(petaKeyboard) do
    table.insert(daftarKode, kode)
end
 
ContextActionService:BindActionAtPriority("PianoKeyboard", function(_, status, input)
    if not panel.Visible then
        return Enum.ContextActionResult.Pass
    end
    local id = "kb_" .. input.KeyCode.Name
    if status == Enum.UserInputState.Begin then
        local midi = midiKeyboard(input.KeyCode)
        if not midi then
            return Enum.ContextActionResult.Sink
        end
        local tuts = tutsMidi[midi]
        if tuts then
            tekanTuts(id, tuts)
        else
            tekan(midi)
        end
        return Enum.ContextActionResult.Sink
    elseif status == Enum.UserInputState.End then
        lepasId(id)
        return Enum.ContextActionResult.Sink
    end
    return Enum.ContextActionResult.Pass
end, false, Enum.ContextActionPriority.High.Value, table.unpack(daftarKode))
 
bangunPapan = function()
    lepasSemua()
    tutsPutih = {}
    tutsHitam = {}
    tutsMidi = {}
    
    if papan then
        papan:Destroy()
    end
    local pil = PILIHAN_TUTS[modeTuts]
    local akhir = pil.awal + pil.jumlah - 1
    
    putih = 0
    for m = pil.awal, akhir do
        if not HITAM[m % 12] then
            putih += 1
        end
    end
    
    tampak = math.max(putih, 8)
    local lebarSkala = putih / tampak
    
    papan = Instance.new("Frame")
    papan.BackgroundTransparency = 1
    papan.Size = UDim2.new(lebarSkala, 0, 1, 0)
    papan.Parent = viewport
    
    local indeks = 0
    local indeksC4 = 0
    for m = pil.awal, akhir do
        if HITAM[m % 12] then
            buatTutsGui(m, true, indeks)
        else
            if m == 60 then
                indeksC4 = indeks
            end
            buatTutsGui(m, false, indeks)
            indeks += 1
        end
    end
    
    if lebarSkala <= 1 then
        maksGeser = 0
        geser = 0
        papan.Position = UDim2.new((1 - lebarSkala) / 2, 0, 0, 0)
    else
        maksGeser = putih - tampak
        geser = math.clamp(indeksC4 - tampak / 2, 0, maksGeser)
        papan.Position = UDim2.new(-geser / tampak, 0, 0, 0)
    end
    kiri.Visible = false
    kanan.Visible = false
    perbaruiLcd()
end
 
local function setGeser(baru)
    geser = math.clamp(baru, 0, maksGeser)
    TweenService:Create(papan, TweenInfo.new(0.15), {Position = UDim2.new(-geser / tampak, 0, 0, 0)}):Play()
end
 
kiri.Activated:Connect(function()
    setGeser(geser - 7)
end)
kanan.Activated:Connect(function()
    setGeser(geser + 7)
end)
 
bangunPapan()
 
-- Terima nada dari pemain lain (dengan radius api unggun!)
task.spawn(function()
    kirim = ReplicatedStorage:WaitForChild("NadaPiano", 15)
    if kirim then
        kirim.OnClientEvent:Connect(function(midi, mode)
            if typeof(midi) == "number" and typeof(mode) == "number" then
                bunyi(INSTRUMEN[mode] and mode or 1, midi, true)
            end
        end)
    end
end)
 
-- Sembunyikan tombol loncat Roblox saat sedang bermain piano
local jumpGuardConn = nil
local function setJumpButtonHidden(hidden)
    local touchGui = playerGui:FindFirstChild("TouchGui")
    local ctrlFrame = touchGui and touchGui:FindFirstChild("TouchControlFrame")
    local jumpBtn = ctrlFrame and ctrlFrame:FindFirstChild("JumpButton")
    if jumpGuardConn then
        jumpGuardConn:Disconnect()
        jumpGuardConn = nil
    end
    if jumpBtn and jumpBtn:IsA("GuiObject") then
        jumpBtn.Visible = not hidden
        if hidden then
            jumpGuardConn = jumpBtn:GetPropertyChangedSignal("Visible"):Connect(function()
                if panel.Visible and jumpBtn.Visible then
                    jumpBtn.Visible = false
                end
            end)
        end
    end
end
 
playerGui.ChildAdded:Connect(function(ch)
    if ch.Name == "TouchGui" then
        task.wait(0.1)
        if panel.Visible then
            setJumpButtonHidden(true)
        end
    end
end)
 
local function pasangKarakter(char)
    local hum = char:WaitForChild("Humanoid", 10)
    if not hum then
        return
    end
    local function cek()
        local seat = hum.SeatPart
        local tampil = (seat ~= nil and seat.Name == "BangkuPiano")
        panel.Visible = tampil
        hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, not tampil)
        setJumpButtonHidden(tampil)
        if not tampil then
            lepasSemua()
        else
            hum:UnequipTools()
            perbaruiLcd()
        end
    end
    hum:GetPropertyChangedSignal("SeatPart"):Connect(cek)
    cek()
end
 
if player.Character then
    task.spawn(pasangKarakter, player.Character)
end
player.CharacterAdded:Connect(pasangKarakter)
 
UserInputService.LastInputTypeChanged:Connect(function(tipe)
    if tipe == Enum.UserInputType.Keyboard and not ADA_KEYBOARD then
        ADA_KEYBOARD = true
        petunjuk.Visible = true
        bangunPapan()
    end
end)

