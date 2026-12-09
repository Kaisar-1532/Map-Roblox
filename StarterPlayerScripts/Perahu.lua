-- LocalScript: taruh di StarterPlayer > StarterPlayerScripts (nama bebas, mis. "Perahu").
-- Menggerakkan dayung perahu dan tangan + badan pendayung (karakter R6 maupun R15) secara berirama saat perahu berjalan.
-- Dijalankan di tiap pemain, jadi semua orang melihat dayung bergerak. Perahu dibuat oleh ScriptServer_Peta2.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
 
-- ===== PENGATURAN (ubah bila gerakan terasa kurang pas) =====
local FREKUENSI_DASAR = 0.8     -- ayunan per detik saat perahu pelan
local FREKUENSI_TAMBAH = 0.9    -- tambahan ayunan per detik saat perahu paling cepat
local AYUN_DAYUNG = 0.55        -- sudut ayun dayung ke depan/belakang (radian)
local ANGKAT_DAYUNG = 0.32      -- sudut dayung terangkat dari air saat kembali ke depan (radian)
local LENGAN_DASAR = 0.9        -- lengan pendayung terangkat ke depan (radian). Tangan terlalu rendah/tinggi: ubah angka ini
local LENGAN_AYUN = 0.5         -- besar ayunan lengan mendorong/menarik (radian)
local AMBANG_LAJU = 0.04        -- di bawah ini perahu dianggap diam
-- ============================================================
 
local TAG = "PerahuDayung"
local perahu = {} -- [model] = {fase, energi, kanan, kiri, char, motor}
 
-- ===== PENGATURAN TAMBAHAN (R15) =====
local SIKU_MIN = 0.25           -- tekukan siku R15 saat tangan terjulur (radian)
local SIKU_MAKS = 0.85          -- tekukan siku R15 saat menarik dayung
local CONDONG_BADAN = 0.14      -- badan R15 condong ke belakang saat menarik (radian)
 
-- kembalikan semua sambungan karakter ke posisi aslinya
local function pulihkan(st)
    if st.motor then
        for _, u in ipairs(st.motor) do
            if u.m and u.m.Parent then
                u.m.C0 = u.asli
            end
        end
    end
    st.motor = nil
    st.char = nil
    st.rig = nil
end
 
-- cari sambungan bahu/siku/pinggang sesuai jenis karakter
local function siapkanKarakter(st, char)
    pulihkan(st)
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum then
        return false
    end
    local rig, daftar = nil, {}
    local function ambil(nama, m)
        if m and m:IsA("Motor6D") then
            daftar[nama] = {m = m, asli = m.C0}
        end
    end
    if hum.RigType == Enum.HumanoidRigType.R15 then
        rig = "R15"
        local ut = char:FindFirstChild("UpperTorso")
        local ka = char:FindFirstChild("RightUpperArm")
        local ki = char:FindFirstChild("LeftUpperArm")
        if not ut then
            return false
        end
        ambil("bahuK", ut:FindFirstChild("RightShoulder"))
        ambil("bahuL", ut:FindFirstChild("LeftShoulder"))
        ambil("sikuK", ka and ka:FindFirstChild("RightElbow"))
        ambil("sikuL", ki and ki:FindFirstChild("LeftElbow"))
        ambil("pinggang", ut:FindFirstChild("Waist"))
    else
        rig = "R6"
        local torso = char:FindFirstChild("Torso")
        if not torso then
            return false
        end
        ambil("bahuK", torso:FindFirstChild("Right Shoulder"))
        ambil("bahuL", torso:FindFirstChild("Left Shoulder"))
    end
    if not (daftar.bahuK and daftar.bahuL) then
        return false
    end
    st.rig, st.char, st.motor, st.m = rig, char, {}, daftar
    for _, u in pairs(daftar) do
        table.insert(st.motor, u)
    end
    return true
end
 
local function daftarkan(m)
    if m:IsA("Model") and not perahu[m] then
        perahu[m] = {fase = 0, energi = 0}
    end
end
for _, m in ipairs(CollectionService:GetTagged(TAG)) do
    daftarkan(m)
end
CollectionService:GetInstanceAddedSignal(TAG):Connect(daftarkan)
CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(m)
    local st = perahu[m]
    if st then
        pulihkan(st)
    end
    perahu[m] = nil
end)
 
-- proses satu perahu per frame (dipisah supaya tidak perlu "continue")
local function perbarui(m, st, dt)
    st.kanan = st.kanan or m:FindFirstChild("EngselDayungKanan", true)
    st.kiri = st.kiri or m:FindFirstChild("EngselDayungKiri", true)
    
    local laju = m:GetAttribute("Laju") or 0
    local id = m:GetAttribute("PendayungId") or 0
    local pemain = nil
    if id ~= 0 then
        pemain = Players:GetPlayerByUserId(id)
    end
    local char = pemain and pemain.Character
    
    -- target: ada pendayung DAN perahu bergerak
    local target = 0
    if char and math.abs(laju) > AMBANG_LAJU then
        target = 1
    end
    st.energi = st.energi + (target - st.energi) * math.min(1, dt * 5)
    if st.energi > 0.01 then
        local hz = FREKUENSI_DASAR + FREKUENSI_TAMBAH * math.min(math.abs(laju), 1)
        local arah = 1
        if laju < 0 then
            arah = -1
        end
        st.fase = st.fase + dt * math.pi * 2 * hz * arah
    end
    local e = st.energi
    if e < 0.01 then
        e = 0
    end
    
    -- ----- dayung -----
    local c, sn = math.cos(st.fase), math.sin(st.fase)
    local ayun = AYUN_DAYUNG * e * c                       -- + = ujung bilah ke haluan
    local angkat = ANGKAT_DAYUNG * e * math.max(0, -sn)    -- bilah terangkat saat kembali ke depan
    if st.kanan then
        st.kanan.Transform = CFrame.Angles(0, ayun, 0) * CFrame.Angles(0, 0, angkat)
    end
    if st.kiri then
        st.kiri.Transform = CFrame.Angles(0, -ayun, 0) * CFrame.Angles(0, 0, -angkat)
    end
    
    -- ----- tangan & badan pendayung mengikuti dayung -----
    if e > 0 and char then
        if st.char ~= char or not st.motor then
            if not siapkanKarakter(st, char) then
                st.char = nil
            end
        end
        if st.motor then
            local mt = st.m
            -- dayung maju ke haluan -> tangan menarik; ke buritan -> tangan mendorong ke depan
            local sudut = (LENGAN_DASAR + LENGAN_AYUN * -c) * e
            if st.rig == "R15" then
                -- lengan R15 menggantung ke bawah: putar sumbu X mengangkatnya ke depan
                mt.bahuK.m.C0 = mt.bahuK.asli * CFrame.Angles(sudut, 0, 0)
                mt.bahuL.m.C0 = mt.bahuL.asli * CFrame.Angles(sudut, 0, 0)
                local tekuk = (SIKU_MIN + (SIKU_MAKS - SIKU_MIN) * (1 + c) / 2) * e
                if mt.sikuK then
                    mt.sikuK.m.C0 = mt.sikuK.asli * CFrame.Angles(tekuk, 0, 0)
                end
                if mt.sikuL then
                    mt.sikuL.m.C0 = mt.sikuL.asli * CFrame.Angles(tekuk, 0, 0)
                end
                if mt.pinggang then
                    mt.pinggang.m.C0 = mt.pinggang.asli * CFrame.Angles(CONDONG_BADAN * c * e, 0, 0)
                end
            else
                mt.bahuK.m.C0 = mt.bahuK.asli * CFrame.Angles(0, 0, sudut)
                mt.bahuL.m.C0 = mt.bahuL.asli * CFrame.Angles(0, 0, -sudut)
            end
        end
    else
        if st.motor then
            pulihkan(st)
        end
    end
end
 
RunService.RenderStepped:Connect(function(dt)
    for m, st in pairs(perahu) do
        if not m.Parent then
            pulihkan(st)
            perahu[m] = nil
        else
            perbarui(m, st, dt)
        end
    end
end)
