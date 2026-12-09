-- BAGIAN 2 dari 3 (ScriptServer_Peta2): taruh di ServerScriptService, di samping Peta1, Peta2, Peta3, Alam.
-- Isi bagian ini: perahu yang bisa dikendarai + piano dan bangkunya.
-- Menunggu bagian sebelumnya selesai, jadi urutan penempatan tidak penting.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local InsertService = game:GetService("InsertService")
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local terrain = workspace.Terrain

-- tunggu bagian sebelumnya
local dunia
local mulaiTunggu = os.clock()
repeat
task.wait(0.5)
local d = workspace:FindFirstChild("Pemandangan")
if d and d:GetAttribute("Bagian1") then
    dunia = d
elseif d and os.clock() - mulaiTunggu > 120 then
    warn("[Peta] bagian sebelumnya (Bagian1) tidak selesai dalam 120 detik; lanjut tanpa menunggu. Pastikan semua script Peta1, Peta2, Peta3 terpasang.")
    dunia = d
end
until dunia

-- ===== PENGATURAN =====
local ID_MODEL_PIANO = 121531911857690
local PIANO_UKURAN = 9              -- lebar piano (stud)
local ARAH_PIANO = 0                -- putar arah hadap piano (derajat). 0 = tuts menghadap +Z (pemain menghadap danau)
local PAKAI_BANGKU_BAWAAN = false
local BANGKU_JARAK = 2.2            -- jarak tengah kursi dari tepi depan tuts
local BANGKU_GESER = Vector3.new(0, 0, 0) -- koreksi manual kursi: X (kanan+), Y (tinggi), Z (maju-mundur)
local ID_MODEL_PERAHU = 74054356791375
local PERAHU_PANJANG = 20            -- panjang perahu (stud). R6 tinggi 5 & lebar badan 2, jadi 20 cukup lega untuk berdiri dan mendayung
local PERAHU_PANJANG_MAKS = 20.5     -- batas panjang (jarak antar tempat naik 21 stud, supaya perahu tidak bertabrakan)
local PERAHU_LEBAR_MIN = 6.5         -- lebar minimal perahu; bila model terlalu ramping, model diperbesar sampai selebar ini
local PERAHU_DUDUK = 0.9             -- tinggi permukaan kursi di atas lantai perahu. Karakter terlalu TINGGI/keluar dari perahu: kecilkan. Terlalu TENGGELAM: besarkan
local PERAHU_PAPAN_DUDUK = true      -- true = beri bangku kayu kecil di bawah tiap kursi supaya tidak terlihat duduk di udara
local PERAHU_KURSI_TENGAH = 0.06     -- titik tengah kedua kursi sepanjang perahu (pecahan panjang; + = buritan)
local PERAHU_JARAK_KURSI = 4.4       -- jarak antar dua kursi (stud). Belakang = pendayung (menghadap depan), depan = penumpang (menghadap belakang)
local PERAHU_PUTAR = 0               -- putar arah model (derajat). Bila perahu jalan MUNDUR saat W, isi 180
local PERAHU_BUATAN_SENDIRI = true    -- true = badan perahu dibuat script (tanpa dayung bawaan model). false = pakai model dari ServerStorage/ID, dayung bawaannya dibuang bila namanya mengandung oar/paddle/dayung
local HILANG_SETELAH = 300           -- detik tanpa penumpang sebelum perahu hilang (300 = 5 menit)
local MAKS_PERAHU = 8                -- jumlah perahu paling banyak sekaligus
local PERAHU_TENGGELAM = 0.5         -- seberapa dalam dasar perahu di bawah permukaan air (besarkan bila melayang)
-- dibaca dari Bagian 1
local RINGAN = dunia:GetAttribute("Ringan") ~= false
local ATAS_PANGGUNG = dunia:GetAttribute("AtasPanggung") or 1.6
local AIR_TERJUN_Z = dunia:GetAttribute("AirTerjunZ") or -288
local PIANO_POS = dunia:GetAttribute("PianoPos") or Vector3.new(0, 0, -3)
-- ======================

local langkah = "mulai"
local function aman(nama, f)
    langkah = nama
    local ok, err = pcall(f)
    if not ok then
        warn("[Peta2] gagal di '" .. nama .. "': " .. tostring(err))
    end
end

local function bangunDunia()
    langkah = "persiapan"
    local acak = Random.new(12)
    local AT = ATAS_PANGGUNG
    
    local function buat(ukuran, cf, warna, bahan, bentuk)
        local p = Instance.new("Part")
        p.Shape = bentuk or Enum.PartType.Block
        p.Size = ukuran
        p.CFrame = cf
        p.Color = warna
        p.Material = bahan or Enum.Material.SmoothPlastic
        p.Anchored = true
        p.TopSurface = Enum.SurfaceType.Smooth
        p.BottomSurface = Enum.SurfaceType.Smooth
        p.Parent = dunia
        return p
    end
    
    local function halus(t)
        t = math.clamp(t, 0, 1)
        return t * t * (3 - 2 * t)
    end
    
    local function lerp(a, b, t)
        return a + (b - a) * t
    end
    
    -- Bola gepeng (elipsoid) untuk batu, semak, dll
    local function elips(ukuran, cf, warna, bahan)
        local p = buat(ukuran, cf, warna, bahan)
        p.CanCollide = false
        p.CastShadow = false
        local m = Instance.new("SpecialMesh")
        m.MeshType = Enum.MeshType.Sphere
        m.Parent = p
        return p
    end
    
    -- Silinder tegak (tiang / cakram)
    local function silV(pusat, tinggi, diameter, warna, bahan)
        return buat(
        Vector3.new(tinggi, diameter, diameter),
        CFrame.new(pusat) * CFrame.Angles(0, 0, math.pi / 2),
        warna,
        bahan,
        Enum.PartType.Cylinder
        )
    end
    
    local function variasi(c, a)
        a = a or 0.05
        return Color3.new(
        math.clamp(c.R + acak:NextNumber(-a, a), 0, 1),
        math.clamp(c.G + acak:NextNumber(-a, a), 0, 1),
        math.clamp(c.B + acak:NextNumber(-a, a), 0, 1)
        )
    end
    
    local function tanpaFisika(p)
        p.CanCollide = false
        p.CastShadow = false
        return p
    end
    
    -- danau (sama dengan Bagian 1)
    local DANAU = {x = 0, z = -166, rx = 150, rz = 150} -- rx = jari-jari rata-rata danau. HARUS SAMA di Peta1/2/3 & Alam
    local AIR = -1.5
    
    local function faktorDanau(x, z)
        local dd = math.sqrt(((x - DANAU.x) / DANAU.rx) ^ 2 + ((z - DANAU.z) / DANAU.rz) ^ 2)
        return 1 - halus((dd - 0.75) / 0.35), dd
    end
    
    local rp = RaycastParams.new()
    rp.FilterType = Enum.RaycastFilterType.Include
    rp.FilterDescendantsInstances = {terrain}
    rp.IgnoreWater = true
    
    local function tanahDi(x, z)
        return workspace:Raycast(Vector3.new(x, 300, z), Vector3.new(0, -400, 0), rp)
    end
    
    local function diTanah(x, z)
        local r = tanahDi(x, z)
        if r then
            return r.Position
        end
        return nil
    end
    
    local kayuGelap = Color3.fromRGB(70, 48, 36)
    local kayuTua = Color3.fromRGB(104, 72, 48)
    local batuTua = Color3.fromRGB(128, 124, 118)
    local hitamTua = Color3.fromRGB(28, 24, 24)
    
    -- Silinder miring dari titik a ke titik b
    local function silinder(a, b, tebal, warna, bahan)
        local panjang = (b - a).Magnitude
        local p = Instance.new("Part")
        p.Shape = Enum.PartType.Cylinder
        p.Size = Vector3.new(panjang, tebal, tebal)
        p.CFrame = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.pi / 2, 0)
        p.Color = warna
        p.Material = bahan
        p.Anchored = true
        p.TopSurface = Enum.SurfaceType.Smooth
        p.BottomSurface = Enum.SurfaceType.Smooth
        p.Parent = dunia
        return p
    end
    
    -- ===== PERAHU (bisa dikendarai) =====
    -- Ukuran untuk R6: panjang 11, lebar 5.6. Kursi depan = VehicleSeat (W/S maju-mundur, A/D belok),
    -- 3 kursi penumpang lain. Perahu bergerak di atas air dan tidak bisa keluar dari danau.
    local daftarPerahu = {}
    
    local function buatPerahuCadangan(x, z, yaw)
        local m = Instance.new("Model")
        m.Name = "Perahu"
        local cf0 = CFrame.new(x, AIR + 0.15, z) * CFrame.Angles(0, yaw, 0)
        local kayuP = Color3.fromRGB(120, 82, 56)
        local kayuP2 = Color3.fromRGB(96, 64, 44)
        
        local lambung = Instance.new("Part")
        lambung.Name = "Lambung"
        lambung.Size = Vector3.new(5.6, 0.5, 11)
        lambung.CFrame = cf0
        lambung.Color = kayuP
        lambung.Material = Enum.Material.Wood
        lambung.Parent = m
        m.PrimaryPart = lambung
        
        local function bagian(ukuran, offset, warna, putar)
            local p = Instance.new("Part")
            p.Size = ukuran
            p.CFrame = cf0 * CFrame.new(offset) * (putar or CFrame.new())
            p.Color = warna or kayuP2
            p.Material = Enum.Material.Wood
            p.TopSurface = Enum.SurfaceType.Smooth
            p.BottomSurface = Enum.SurfaceType.Smooth
            p.Massless = true
            p.Parent = m
            local w = Instance.new("WeldConstraint")
            w.Part0 = lambung
            w.Part1 = p
            w.Parent = p
            return p
        end
        
        -- dinding kiri-kanan (sedikit miring keluar) dan haluan runcing
        for _, sx in ipairs({-1, 1}) do
            bagian(Vector3.new(0.35, 1.6, 9.2), Vector3.new(sx * 2.85, 0.9, 0.2))
            bagian(Vector3.new(0.35, 1.6, 3.6), Vector3.new(sx * 1.7, 0.9, -5.2), nil, CFrame.Angles(0, sx * 0.55, 0))
        end
        bagian(Vector3.new(5.2, 1.6, 0.35), Vector3.new(0, 0.9, 5.05))
        -- kursi penumpang di dalam (tinggi duduk ~1.5 dari lantai perahu)
        local function kursi(kelas, nama, offset)
            local s = Instance.new(kelas)
            s.Name = nama
            s.Size = Vector3.new(4.4, 0.4, 1.6)
            s.CFrame = cf0 * CFrame.new(offset)
            s.Color = Color3.fromRGB(150, 104, 66)
            s.Material = Enum.Material.Wood
            s.TopSurface = Enum.SurfaceType.Smooth
            s.BottomSurface = Enum.SurfaceType.Smooth
            s.Massless = true
            if kelas == "VehicleSeat" then
                s.MaxSpeed = 0
                s.Torque = 0
                s.TurnSpeed = 0
            end
            s.Parent = m
            local w = Instance.new("WeldConstraint")
            w.Part0 = lambung
            w.Part1 = s
            w.Parent = s
            return s
        end
        -- VehicleSeat di tengah-depan; sandaran kursi di belakangnya
        local kemudi = kursi("VehicleSeat", "KursiKemudi", Vector3.new(0, 1.55, -1.2))
        -- kursi penumpang (Seat biasa): kiri/kanan dua baris belakang & depan
        kursi("Seat", "KursiPenumpang1", Vector3.new(0, 1.55, 1.4))
        kursi("Seat", "KursiPenumpang2", Vector3.new(0, 1.55, 3.6))
        kursi("Seat", "KursiPenumpang3", Vector3.new(0, 1.55, -3.4))
        -- lampu kecil di haluan
        local lp = bagian(Vector3.new(0.6, 0.6, 0.6), Vector3.new(0, 1.7, -5.8), Color3.fromRGB(255, 205, 130))
        lp.Material = Enum.Material.Neon
        local c = Instance.new("PointLight")
        c.Color = Color3.fromRGB(255, 185, 110)
        c.Range = 18
        c.Brightness = 1.2
        c.Shadows = false
        c.Parent = lp
        
        m.Parent = dunia
        lambung.CanCollide = true
        
        -- Penggerak: kecepatan dan arah ditahan oleh constraint, tinggi permukaan air ditahan
        local att = Instance.new("Attachment")
        att.Parent = lambung
        local lv = Instance.new("LinearVelocity")
        lv.Attachment0 = att
        lv.RelativeTo = Enum.ActuatorRelativeTo.World
        lv.MaxForce = 1e6
        lv.VectorVelocity = Vector3.zero
        lv.Parent = lambung
        local ao = Instance.new("AlignOrientation")
        ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
        ao.Attachment0 = att
        ao.RigidityEnabled = false
        ao.MaxTorque = 1e6
        ao.Responsiveness = 25
        ao.CFrame = cf0.Rotation
        ao.Parent = lambung
        local ap = Instance.new("AlignPosition")
        ap.Mode = Enum.PositionAlignmentMode.OneAttachment
        ap.Attachment0 = att
        ap.ForceLimitMode = Enum.ForceLimitMode.PerAxis
        ap.MaxAxesForce = Vector3.new(0, 1e6, 0)
        ap.Responsiveness = 20
        ap.Position = Vector3.new(0, AIR + 0.15, 0)
        ap.Parent = lambung
        
        lambung:SetNetworkOwner(nil)
        table.insert(daftarPerahu, {
        m = m, lambung = lambung, kemudi = kemudi, lv = lv, ao = ao, yaw = yaw,
        kec = 0, awal = cf0,
        })
        return m
    end
    
    -- ----- Perahu dari model asli (ID_MODEL_PERAHU) -----
    -- Model dimuat sekali, dirapikan (diluruskan, diskala, ditaruh di permukaan air), lalu dikloning 3x.
    -- Badan tak terlihat "Lambung" jadi penggerak; semua bagian model di-weld ke situ.
    local templatPerahu = nil   -- nil = belum dicoba, false = gagal, Model = siap
    local ukuranPerahu = Vector3.new(5.6, 3, PERAHU_PANJANG)
    
    local function kotakPerahu(m)
        local mn = Vector3.new(math.huge, math.huge, math.huge)
        local mx = Vector3.new(-math.huge, -math.huge, -math.huge)
        for _, d in ipairs(m:GetDescendants()) do
            if d:IsA("BasePart") then
                local c, s = d.CFrame, d.Size
                local r, u, l = c.RightVector, c.UpVector, c.LookVector
                local e = Vector3.new(
                0.5 * (math.abs(r.X) * s.X + math.abs(u.X) * s.Y + math.abs(l.X) * s.Z),
                0.5 * (math.abs(r.Y) * s.X + math.abs(u.Y) * s.Y + math.abs(l.Y) * s.Z),
                0.5 * (math.abs(r.Z) * s.X + math.abs(u.Z) * s.Y + math.abs(l.Z) * s.Z)
                )
                mn = mn:Min(d.Position - e)
                mx = mx:Max(d.Position + e)
            end
        end
        return mn, mx
    end
    
    
    -- ----- Badan perahu buatan sendiri (mirip perahu dayung kayu dari model asli) -----
    -- Lunas runcing di kedua ujung, dinding papan bersusun yang melebar keluar, bibir perahu, dan bangku.
    -- Dayungnya hanya dayung beranimasi dari script ini (tidak ada dayung ganda).
    local function buatBadanPerahu(m)
        local P, W, N = 20, 6.8, 20            -- panjang, lebar maksimum, jumlah irisan
        local kayuA = Color3.fromRGB(122, 78, 48)
        local kayuB = Color3.fromRGB(100, 63, 40)
        local kayuBibir = Color3.fromRGB(150, 100, 62)
        local function bagian(nama, ukuran, cf, warna)
            local p = Instance.new("Part")
            p.Name = nama
            p.Size = ukuran
            p.CFrame = cf
            p.Color = warna
            p.Material = Enum.Material.Wood
            p.TopSurface = Enum.SurfaceType.Smooth
            p.BottomSurface = Enum.SurfaceType.Smooth
            p.Anchored = true
            p.Parent = m
            return p
        end
        local function lebar(z)
            local u = math.clamp(math.abs(z) / (P / 2), 0, 1)
            return W * (1 - u ^ 2.4) ^ 0.55
        end
        local function atas(z) -- tinggi tepi dinding (naik di haluan & buritan)
            local u = math.abs(z) / (P / 2)
            return 1.95 + 0.7 * u * u
        end
        local seg = P / N
        for i = 1, N do
            local z1 = -P / 2 + (i - 1) * seg
            local z2 = z1 + seg
            local zc = (z1 + z2) / 2
            local w1, w2 = lebar(z1) / 2, lebar(z2) / 2
            bagian("Lantai", Vector3.new(math.max(w1 + w2 - 0.3, 0.2), 0.9, seg + 0.05), CFrame.new(0, 0.45, zc), kayuB)
            local tinggi = (atas(z1) + atas(z2)) / 2 - 0.25
            for _, sisi in ipairs({-1, 1}) do
                local a = Vector3.new(sisi * w1, 0, z1)
                local b = Vector3.new(sisi * w2, 0, z2)
                local mid = (a + b) / 2
                local arah = b - a -- selalu mengarah ke +Z, jadi condong keluar = sisi * sudut
                local panjang = arah.Magnitude + 0.08
                local dasar = CFrame.new(mid.X, 0.25 + tinggi / 2, mid.Z) * CFrame.lookAt(Vector3.zero, arah) * CFrame.Angles(0, 0, sisi * 0.2)
                local ph = tinggi / 2
                for k = 0, 1 do
                    bagian("PapanDinding", Vector3.new(0.24, ph - 0.02, panjang), dasar * CFrame.new(0, (k - 0.5) * ph, 0), k == 0 and kayuB or kayuA)
                end
                bagian("BibirPerahu", Vector3.new(0.42, 0.16, panjang + 0.05), dasar * CFrame.new(0, tinggi / 2 + 0.04, 0), kayuBibir)
            end
        end
        -- tiang haluan & buritan
        for _, sz in ipairs({-1, 1}) do
            bagian("TiangUjung", Vector3.new(0.3, 2.4, 0.7), CFrame.new(0, 1.45, sz * (P / 2 - 0.35)), kayuBibir)
        end
        -- dua bangku hiasan di ujung (bangku duduk pemain dibuat terpisah di tengah)
        for _, zb in ipairs({-5.2, 6.8}) do
            bagian("BangkuHias", Vector3.new(math.max(lebar(zb) - 0.5, 0.5), 0.22, 1.0), CFrame.new(0, 1.5, zb), kayuBibir)
        end
    end
    
    local function siapkanTemplat()
        if templatPerahu ~= nil then
            return templatPerahu or nil
        end
        templatPerahu = false
        local m = Instance.new("Model")
        m.Name = "ModelPerahu"
        -- cara 1: model dari ServerStorage (taruh dan beri nama "ModelPerahu"); cara 2: unduh dari ID
        local lokal = ServerStorage:FindFirstChild("ModelPerahu")
        if PERAHU_BUATAN_SENDIRI then
            buatBadanPerahu(m)
        elseif lokal then
            for _, anak in ipairs(lokal:GetChildren()) do
                anak:Clone().Parent = m
            end
        else
            local ok, hasil = pcall(function()
                return InsertService:LoadAsset(ID_MODEL_PERAHU)
            end)
            if not ok or not hasil then
                warn("[Peta] model perahu gagal dimuat (pakai perahu cadangan). Taruh modelnya di ServerStorage dengan nama 'ModelPerahu'. Detail:", hasil)
                return nil
            end
            for _, anak in ipairs(hasil:GetChildren()) do
                anak.Parent = m
            end
            hasil:Destroy()
        end
        
        -- bersihkan: script, suara, sambungan lama, gaya bawaan
        local buang, jumlahBagian = {}, 0
        for _, d in ipairs(m:GetDescendants()) do
            local nm = d.Name:lower()
            if not PERAHU_BUATAN_SENDIRI and d:IsA("BasePart") and (nm:find("oar") or nm:find("paddle") or nm:find("dayung")) then
                table.insert(buang, d) -- dayung bawaan model (supaya tidak ganda dengan dayung beranimasi)
            elseif d:IsA("LuaSourceContainer") or d:IsA("Sound") or d:IsA("JointInstance") or d:IsA("WeldConstraint")
                or d:IsA("Constraint") or d:IsA("BodyMover") or d:IsA("Humanoid") then
                table.insert(buang, d)
            elseif d:IsA("BasePart") then
                jumlahBagian += 1
                d.Anchored = false
                d.Massless = true
                -- badan perahu harus padat (tidak transparan); tabrakan dimatikan, lantai dibuat sendiri di buatPerahuModel
                if d.Transparency > 0.05 and d.Transparency < 0.95 then
                    d.Transparency = 0
                end
                d.CanCollide = false
            end
        end
        for _, d in ipairs(buang) do
            d:Destroy()
        end
        if jumlahBagian == 0 then
            warn("[Peta] model perahu kosong (pakai perahu cadangan).")
            m:Destroy()
            return nil
        end
        
        -- luruskan: sumbu terpanjang jadi sumbu Z (haluan = -Z)
        local mn, mx = kotakPerahu(m)
        local ext = mx - mn
        if ext.X > ext.Z * 1.15 then
            m:PivotTo(CFrame.Angles(0, math.pi / 2, 0) * m:GetPivot())
        end
        if PERAHU_PUTAR ~= 0 then
            m:PivotTo(CFrame.Angles(0, math.rad(PERAHU_PUTAR), 0) * m:GetPivot())
        end
        mn, mx = kotakPerahu(m)
        ext = mx - mn
        if ext.Z > 0.1 then
            local skala = PERAHU_PANJANG / ext.Z
            if ext.X * skala < PERAHU_LEBAR_MIN then
                skala = PERAHU_LEBAR_MIN / ext.X
            end
            skala = math.min(skala, PERAHU_PANJANG_MAKS / ext.Z)
            pcall(function()
                m:ScaleTo(m:GetScale() * skala)
            end)
        end
        -- pusatkan: tengah di (0,0), dasar di y = 0
        mn, mx = kotakPerahu(m)
        m:PivotTo(CFrame.new(-(mn.X + mx.X) / 2, -mn.Y, -(mn.Z + mx.Z) / 2) * m:GetPivot())
        mn, mx = kotakPerahu(m)
        ukuranPerahu = mx - mn
        templatPerahu = m
        return m
    end
    
    local function buatPerahuModel(sumber, x, z, yaw)
        local ext = ukuranPerahu
        local yDasar = AIR - PERAHU_TENGGELAM
        local m = sumber:Clone()
        m.Name = "Perahu"
        m:PivotTo(CFrame.new(x, yDasar, z) * CFrame.Angles(0, yaw, 0) * sumber:GetPivot())
        
        local lambung = Instance.new("Part")
        lambung.Name = "Lambung"
        lambung.Size = Vector3.new(math.max(ext.X * 0.7, 2), 0.5, math.max(ext.Z * 0.8, 4))
        lambung.CFrame = CFrame.new(x, yDasar + 0.25, z) * CFrame.Angles(0, yaw, 0)
        lambung.Transparency = 1
        lambung.CanCollide = false
        lambung.CanTouch = false
        lambung.CanQuery = false
        lambung.Parent = m
        m.PrimaryPart = lambung
        m.Parent = dunia
        
        -- kursi bawaan model dimatikan; kursi baru dibuat pas dengan lantai perahu
        for _, d in ipairs(m:GetDescendants()) do
            if d:IsA("Seat") or d:IsA("VehicleSeat") then
                d.Disabled = true
            end
        end
        
        -- ukur permukaan perahu: tembak sinar ke bawah, ambil yang terendah dari beberapa titik
        local _, kotakM = m:GetBoundingBox()
        local atasM = lambung.Position.Y + kotakM.Y + 3
        local rpm = RaycastParams.new()
        rpm.FilterType = Enum.RaycastFilterType.Include
        rpm.FilterDescendantsInstances = {m}
        local function lantaiDi(zLokal)
            local terendah
            for _, f in ipairs({-0.18, 0, 0.18}) do
                local titik = lambung.CFrame * Vector3.new(f * ext.X, 0, zLokal)
                local hit = workspace:Raycast(Vector3.new(titik.X, atasM, titik.Z), Vector3.new(0, -(kotakM.Y + 12), 0), rpm)
                if hit and (not terendah or hit.Position.Y < terendah) then
                    terendah = hit.Position.Y
                end
            end
            return math.clamp(terendah or (yDasar + 0.6), yDasar + 0.2, yDasar + math.max(ext.Y * 0.5, 0.6))
        end
        
        local zTengah = ext.Z * PERAHU_KURSI_TENGAH
        local zPendayung = zTengah + PERAHU_JARAK_KURSI / 2   -- belakang (buritan)
        local zPenumpang = zTengah - PERAHU_JARAK_KURSI / 2   -- depan (haluan)
        local yLantai = math.max(lantaiDi(zTengah), AIR + 0.25)
        local lebarLantai = math.max(ext.X - 1, 3)
        
        -- ===== LANTAI PADAT (tak terlihat): orang bisa berdiri di perahu tanpa duduk =====
        local lantai = Instance.new("Part")
        lantai.Name = "LantaiPerahu"
        lantai.Size = Vector3.new(lebarLantai, 0.6, ext.Z * 0.78)
        lantai.CFrame = lambung.CFrame * CFrame.new(0, (yLantai - 0.3) - lambung.Position.Y, 0)
        lantai.Transparency = 1
        lantai.CanCollide = true
        lantai.CanQuery = false
        lantai.CanTouch = false
        lantai.Massless = true
        lantai.Parent = m
        
        -- ===== DUA KURSI: pendayung (belakang, hadap depan) & penumpang (depan, hadap belakang) =====
        local function kursiBaru(kelas, nama, zLokal, hadap, penunjuk)
            local atasKursi = yLantai + PERAHU_DUDUK
            local s = Instance.new(kelas)
            s.Name = nama
            s.Size = Vector3.new(2.4, 0.4, 2.2)
            s.CFrame = lambung.CFrame * CFrame.new(0, (atasKursi - 0.2) - lambung.Position.Y, zLokal) * CFrame.Angles(0, hadap, 0)
            s.Transparency = 1
            s.CanCollide = false
            s.CanQuery = false
            s.Parent = m
            
            if PERAHU_PAPAN_DUDUK then
                -- bangku kayu kecil: papan duduk + dua kaki
                local kayu = Color3.fromRGB(150, 104, 66)
                local kayuGelapPerahu = Color3.fromRGB(104, 72, 48)
                local papan = Instance.new("Part")
                papan.Name = "PapanDuduk"
                papan.Size = Vector3.new(3.2, 0.3, 1.6)
                papan.CFrame = s.CFrame * CFrame.new(0, -0.2 - 0.15, 0)
                papan.Color = kayu
                papan.Material = Enum.Material.Wood
                papan.TopSurface = Enum.SurfaceType.Smooth
                papan.BottomSurface = Enum.SurfaceType.Smooth
                papan.CanCollide = false
                papan.CanQuery = false
                papan.Parent = m
                local tinggiKaki = math.max(atasKursi - 0.5 - yLantai, 0.1)
                for _, dx in ipairs({-1.3, 1.3}) do
                    local kaki = Instance.new("Part")
                    kaki.Name = "KakiBangku"
                    kaki.Size = Vector3.new(0.35, tinggiKaki, 1.3)
                    kaki.CFrame = papan.CFrame * CFrame.new(dx, -0.15 - tinggiKaki / 2, 0)
                    kaki.Color = kayuGelapPerahu
                    kaki.Material = Enum.Material.Wood
                    kaki.CanCollide = false
                    kaki.CanQuery = false
                    kaki.Parent = m
                end
            end
            
            -- duduk otomatis: begitu pemain menyentuh kursi, langsung duduk (tanpa tombol)
            local terakhirTurun = 0
            s:GetPropertyChangedSignal("Occupant"):Connect(function()
                if s.Occupant == nil then
                    terakhirTurun = os.clock() -- jeda singkat supaya pemain bisa turun tanpa langsung duduk lagi
                end
            end)
            s.Touched:Connect(function(bag)
                if s.Occupant or os.clock() - terakhirTurun < 2 then
                    return
                end
                local char = bag:FindFirstAncestorOfClass("Model")
                local hum = char and char:FindFirstChildOfClass("Humanoid")
                if hum and hum.Health > 0 and hum.SeatPart == nil then
                    s:Sit(hum)
                end
            end)
            return s
        end
        
        local kemudi = kursiBaru("VehicleSeat", "KursiKemudi", zPendayung, 0, "Pendayung (W/S maju-mundur, A/D belok)")
        kemudi.MaxSpeed = 0
        kemudi.Torque = 0
        kemudi.TurnSpeed = 0
        kursiBaru("Seat", "KursiPenumpang1", zPenumpang, math.pi, "Penumpang")
        
        -- siapa yang sedang mendayung (dibaca LocalScript_Perahu untuk animasi tangan + dayung)
        m:SetAttribute("Laju", 0)
        m:SetAttribute("PendayungId", 0)
        kemudi:GetPropertyChangedSignal("Occupant"):Connect(function()
            local occ = kemudi.Occupant
            local pl = occ and Players:GetPlayerFromCharacter(occ.Parent)
            m:SetAttribute("PendayungId", pl and pl.UserId or 0)
        end)
        
        -- ===== PENYANGGA DAYUNG (kiri & kanan pendayung) =====
        local xKunci = math.max(lebarLantai / 2 - 0.15, 1.8)
        local zKunci = zPendayung - 0.8
        local yKunci = yLantai + PERAHU_DUDUK + 1.5          -- setinggi tangan pendayung
        local gelapKunci = Color3.fromRGB(70, 50, 38)
        for _, sisi in ipairs({-1, 1}) do
            local tinggiTiang = yKunci - yLantai
            local tiang = Instance.new("Part")
            tiang.Name = "TiangDayung"
            tiang.Shape = Enum.PartType.Cylinder
            tiang.Size = Vector3.new(tinggiTiang, 0.4, 0.4)
            tiang.CFrame = lambung.CFrame * CFrame.new(sisi * xKunci, (yLantai + yKunci) / 2 - lambung.Position.Y, zKunci) * CFrame.Angles(0, 0, math.pi / 2)
            tiang.Color = gelapKunci
            tiang.Material = Enum.Material.Wood
            tiang.CanCollide = false
            tiang.CanQuery = false
            tiang.Parent = m
            local garpu = Instance.new("Part")
            garpu.Name = "GarpuDayung"
            garpu.Size = Vector3.new(0.7, 0.35, 0.9)
            garpu.CFrame = lambung.CFrame * CFrame.new(sisi * xKunci, (yKunci - 0.15) - lambung.Position.Y, zKunci)
            garpu.Color = Color3.fromRGB(176, 150, 104)
            garpu.Material = Enum.Material.Metal
            garpu.CanCollide = false
            garpu.CanQuery = false
            garpu.Parent = m
        end
        
        -- weld semua bagian ke lambung
        for _, d in ipairs(m:GetDescendants()) do
            if d:IsA("BasePart") and d ~= lambung then
                d.Anchored = false
                d.Massless = true
                local w = Instance.new("WeldConstraint")
                w.Part0 = lambung
                w.Part1 = d
                w.Parent = d
            end
        end
        
        -- ===== DUA DAYUNG (digerakkan lewat Motor6D; animasinya dijalankan LocalScript_Perahu) =====
        local PJ_LUAR, PJ_DALAM = 5.4, 1.9    -- panjang dayung di luar & di dalam penyangga
        local alfa = math.asin(math.clamp((yKunci - (AIR - 0.25)) / PJ_LUAR, 0.08, 0.75)) -- miring ke bawah supaya bilah menyentuh air
        for _, sisi in ipairs({-1, 1}) do
            local c0 = CFrame.new(sisi * xKunci, yKunci - lambung.Position.Y, zKunci)
            local poros = Instance.new("Part")
            poros.Name = "PorosDayung"
            poros.Size = Vector3.new(0.35, 0.35, 0.35)
            poros.Transparency = 1
            poros.CanCollide = false
            poros.CanQuery = false
            poros.CanTouch = false
            poros.Massless = true
            poros.CFrame = lambung.CFrame * c0
            poros.Parent = m
            local mot = Instance.new("Motor6D")
            mot.Name = sisi > 0 and "EngselDayungKanan" or "EngselDayungKiri"
            mot.Part0 = lambung
            mot.Part1 = poros
            mot.C0 = c0
            mot.Parent = poros
            
            local miring = CFrame.Angles(0, 0, -sisi * alfa)
            local function bagianDayung(nama, ukuran, tengah, warna, bahan, bentuk)
                local p = Instance.new("Part")
                p.Name = nama
                p.Shape = bentuk or Enum.PartType.Block
                p.Size = ukuran
                p.CFrame = poros.CFrame * miring * CFrame.new(sisi * tengah, 0, 0)
                p.Color = warna
                p.Material = bahan
                p.TopSurface = Enum.SurfaceType.Smooth
                p.BottomSurface = Enum.SurfaceType.Smooth
                p.CanCollide = false
                p.CanQuery = false
                p.CanTouch = false
                p.CastShadow = false
                p.Massless = true
                p.Parent = m
                local w = Instance.new("WeldConstraint")
                w.Part0 = poros
                w.Part1 = p
                w.Parent = p
                return p
            end
            local kayu = Color3.fromRGB(176, 128, 82)
            -- gagang (dipegang tangan), batang, bilah, dan garis merah di leher bilah
            bagianDayung("GagangDayung", Vector3.new(1.1, 0.36, 0.36), -PJ_DALAM + 0.55, Color3.fromRGB(70, 50, 38), Enum.Material.Wood, Enum.PartType.Cylinder)
            bagianDayung("BatangDayung", Vector3.new(PJ_LUAR - 1.6 + PJ_DALAM - 1.1, 0.26, 0.26), (-PJ_DALAM + 1.1 + PJ_LUAR - 1.6) / 2, kayu, Enum.Material.Wood, Enum.PartType.Cylinder)
            bagianDayung("BilahDayung", Vector3.new(1.7, 1.0, 0.12), PJ_LUAR - 0.85, Color3.fromRGB(196, 150, 100), Enum.Material.Wood)
            bagianDayung("LeherBilah", Vector3.new(0.28, 1.04, 0.15), PJ_LUAR - 1.6, Color3.fromRGB(150, 52, 40), Enum.Material.Wood)
        end
        CollectionService:AddTag(m, "PerahuDayung")
        
        -- penggerak (sama seperti perahu lama)
        local att = Instance.new("Attachment")
        att.Parent = lambung
        local lv = Instance.new("LinearVelocity")
        lv.Attachment0 = att
        lv.RelativeTo = Enum.ActuatorRelativeTo.World
        lv.MaxForce = 1e6
        lv.VectorVelocity = Vector3.zero
        lv.Parent = lambung
        local ao = Instance.new("AlignOrientation")
        ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
        ao.Attachment0 = att
        ao.RigidityEnabled = false
        ao.MaxTorque = 1e6
        ao.Responsiveness = 25
        ao.CFrame = lambung.CFrame.Rotation
        ao.Parent = lambung
        local ap = Instance.new("AlignPosition")
        ap.Mode = Enum.PositionAlignmentMode.OneAttachment
        ap.Attachment0 = att
        ap.ForceLimitMode = Enum.ForceLimitMode.PerAxis
        ap.MaxAxesForce = Vector3.new(0, 1e6, 0)
        ap.Responsiveness = 20
        ap.Position = Vector3.new(0, yDasar + 0.25, 0)
        ap.Parent = lambung
        
        lambung:SetNetworkOwner(nil)
        table.insert(daftarPerahu, {
        m = m, lambung = lambung, kemudi = kemudi, lv = lv, ao = ao, yaw = yaw,
        kec = 0, awal = lambung.CFrame, ap = ap, yBase = yDasar + 0.25, fase = acak:NextNumber(0, 6.28),
        })
        return m
    end
    
    local function buatPerahu(x, z, yaw)
        local t = siapkanTemplat()
        if t then
            local sisi = (x >= 0) and 1 or -1
            local xx = sisi * (12.5 + ukuranPerahu.X / 2) -- rapat ke tempat naik (tepi tempat naik di x = 12.1)
            local ok, hasil = pcall(buatPerahuModel, t, xx, z, yaw)
            if ok then
                return hasil
            end
            warn("[Peta] perahu model gagal dipasang, pakai perahu cadangan:", hasil)
        end
        return buatPerahuCadangan(x, z, yaw)
    end
    
    aman("perahu", function()
        -- dua perahu di kiri-kanan dermaga (sejajar tempat naik di Peta1)
        -- (harus sejajar tempat naik di Peta1: kanan z -78, kiri z -92; di air dalam, jauh dari tepi pantai)
        buatPerahu(15, -78, 0)
        buatPerahu(-15, -92, 0)
    end)
    
    -- ===== TIANG PEMANGGIL PERAHU di tiap tempat naik =====
    aman("tiang pemanggil", function()
        local terakhirPanggil = {}
        Players.PlayerRemoving:Connect(function(p)
            terakhirPanggil[p] = nil
        end)
        for _, slot in ipairs({{sisi = 1, z = -78}, {sisi = -1, z = -92}}) do
            local x, z = slot.sisi * 8.1, slot.z + 1.8
            buat(Vector3.new(0.5, 4.2, 0.5), CFrame.new(x, AT + 2.1, z), kayuGelap, Enum.Material.Wood)
            local papan = buat(Vector3.new(0.35, 1.2, 1.8), CFrame.new(x, AT + 3.7, z), kayuTua, Enum.Material.Wood)
            local lampu = tanpaFisika(buat(Vector3.new(0.7, 0.7, 0.7), CFrame.new(x, AT + 4.65, z), Color3.fromRGB(255, 205, 130), Enum.Material.Neon, Enum.PartType.Ball))
            local c = Instance.new("PointLight")
            c.Color = Color3.fromRGB(255, 185, 110)
            c.Range = 12
            c.Parent = lampu
            
            local bb = Instance.new("BillboardGui")
            bb.Size = UDim2.new(0, 170, 0, 34)
            bb.StudsOffset = Vector3.new(0, 2.4, 0)
            bb.MaxDistance = 40
            bb.Parent = papan
            local teks = Instance.new("TextLabel")
            teks.Size = UDim2.new(1, 0, 1, 0)
            teks.BackgroundTransparency = 0.35
            teks.BackgroundColor3 = Color3.fromRGB(20, 20, 24)
            teks.TextColor3 = Color3.fromRGB(255, 225, 140)
            teks.Font = Enum.Font.GothamBold
            teks.TextScaled = true
            teks.Text = "⛵ Panggil Perahu"
            teks.Parent = bb
            
            local pp = Instance.new("ProximityPrompt")
            pp.ActionText = "Panggil"
            pp.ObjectText = "Perahu"
            pp.HoldDuration = 0.4
            pp.MaxActivationDistance = 10
            pp.RequiresLineOfSight = false
            pp.Parent = papan
            
            local versi = 0
            local function pesan(isi)
                versi += 1
                local saya = versi
                teks.Text = isi
                task.delay(3, function()
                    if versi == saya then
                        teks.Text = "⛵ Panggil Perahu"
                    end
                end)
            end
            
            pp.Triggered:Connect(function(pemain)
                local xSlot = slot.sisi * (12.5 + ukuranPerahu.X / 2)
                for _, b in ipairs(daftarPerahu) do
                    local p = b.lambung.Position
                    if b.lambung.Parent and math.sqrt((p.X - xSlot) ^ 2 + (p.Z - slot.z) ^ 2) < 18 then
                        pesan("Perahu masih ada di sini")
                        return
                    end
                end
                if #daftarPerahu >= MAKS_PERAHU then
                    pesan("Perahu sedang penuh, coba lagi")
                    return
                end
                if terakhirPanggil[pemain] and os.clock() - terakhirPanggil[pemain] < 15 then
                    pesan("Tunggu sebentar")
                    return
                end
                terakhirPanggil[pemain] = os.clock()
                buatPerahu(slot.sisi * 15, slot.z, 0)
                pesan("Perahu datang!")
            end)
        end
    end)
    
    -- apakah ada pemain di dalam / di atas perahu
    local function adaOrang(b)
        if b.kemudi.Occupant then
            return true
        end
        for _, d in ipairs(b.m:GetChildren()) do
            if d:IsA("Seat") and d.Occupant then
                return true
            end
        end
        for _, pl in ipairs(Players:GetPlayers()) do
            local akar = pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
            if akar then
                local r = b.lambung.CFrame:PointToObjectSpace(akar.Position)
                if math.abs(r.X) < 5 and math.abs(r.Z) < 11 and r.Y > -2 and r.Y < 10 then
                    return true
                end
            end
        end
        return false
    end
    
    local waktuCekKosong = 0
    game:GetService("RunService").Heartbeat:Connect(function(dt)
        waktuCekKosong += dt
        if waktuCekKosong < 1 then
            return
        end
        local lewat = waktuCekKosong
        waktuCekKosong = 0
        for i = #daftarPerahu, 1, -1 do
            local b = daftarPerahu[i]
            if not b.lambung.Parent then
                table.remove(daftarPerahu, i)
            elseif adaOrang(b) then
                b.kosong = 0
            else
                b.kosong = (b.kosong or 0) + lewat
                if b.kosong >= HILANG_SETELAH then
                    b.m:Destroy()
                    table.remove(daftarPerahu, i)
                end
            end
        end
    end)
    
    -- air cukup dalam untuk perahu? (dasar minimal 1.2 stud di bawah permukaan)
    local function cukupDalam(titik)
        local hit = tanahDi(titik.X, titik.Z)
        return hit == nil or hit.Position.Y < AIR - 1.2
    end
    
    -- Loop kendali perahu (server)
    local MAKS_KEC, PERCEPAT, BELOK = 24, 16, 1.2
    game:GetService("RunService").Heartbeat:Connect(function(dt)
        for _, b in ipairs(daftarPerahu) do
            if b.lambung.Parent then
                local gas = b.kemudi.ThrottleFloat
                local belok = b.kemudi.SteerFloat
                local ada = b.kemudi.Occupant ~= nil
                if not ada then
                    gas, belok = 0, 0
                end
                -- percepat / rem
                local target = gas * MAKS_KEC
                if gas == 0 then
                    b.kec = b.kec * math.max(0, 1 - 1.5 * dt)
                else
                    b.kec += math.clamp(target - b.kec, -PERCEPAT * 1.5 * dt, PERCEPAT * dt)
                end
                -- belok hanya bila bergerak; mundur membalik arah
                local faktor = math.clamp(math.abs(b.kec) / 6, 0, 1) * (b.kec >= 0 and 1 or -1)
                b.yaw -= belok * BELOK * faktor * dt
                local arah = CFrame.Angles(0, b.yaw, 0)
                local depan = arah.LookVector -- haluan = -Z lambung
                local v = depan * b.kec
                -- bisa ke mana saja yang airnya cukup dalam: danau, sungai, laut
                local pos = b.lambung.Position
                if math.abs(b.kec) > 0.3 then
                    local maju = depan * (b.kec >= 0 and 1 or -1)
                    local samping = arah.RightVector * 3
                    local ujung = pos + maju * (ukuranPerahu.Z / 2 + 1)
                    if not (cukupDalam(ujung) and cukupDalam(pos + maju * 5 + samping) and cukupDalam(pos + maju * 5 - samping)) then
                        b.kec = 0
                        v = -maju * 2.5 -- mundur pelan menjauhi tepian
                    end
                end
                b.lv.VectorVelocity = Vector3.new(v.X, 0, v.Z)
                -- kecepatan relatif (-1..1) dibaca client untuk menggerakkan dayung & tangan; dibatasi 10x/detik
                b.tLapor = (b.tLapor or 0) + dt
                if b.tLapor > 0.1 then
                    b.tLapor = 0
                    local laju = math.floor(b.kec / MAKS_KEC * 50 + 0.5) / 50
                    if b.m:GetAttribute("Laju") ~= laju then
                        b.m:SetAttribute("Laju", laju)
                    end
                end
                -- goyangan lembut di atas air + condong saat berbelok
                local t = os.clock() + (b.fase or 0)
                local miring = -belok * 0.07 * math.clamp(math.abs(b.kec) / 12, 0, 1)
                b.ao.CFrame = arah * CFrame.Angles(math.sin(t * 0.8) * 0.012, 0, math.sin(t * 1.3) * 0.02 + miring)
                if b.ap then
                    b.ap.Position = Vector3.new(0, b.yBase + math.sin(t * 1.1) * 0.07, 0)
                end
            end
        end
    end)
    
    -- ===== PEMBERSIH MODEL =====
    local function bersihkanModel(m)
        for _, d in ipairs(m:GetDescendants()) do
            if d:IsA("LuaSourceContainer") or d:IsA("Sound") then
                d:Destroy()
            elseif d:IsA("BasePart") then
                d.Anchored = true
                if d:IsA("Seat") then
                    d.Disabled = true
                end
            end
        end
    end
    
    -- ===== BANGKU PIANO: tepat di TENGAH tuts, menghadap piano =====
    -- hadap = arah depan piano (dari piano ke pemain), mendatar
    local function buatBangku(x, z, tinggiDudukan, hadap)
        local rot = CFrame.lookAt(Vector3.zero, Vector3.new(-hadap.X, 0, -hadap.Z))
        local dasar = CFrame.new(x, 0, z) * rot
        local kulit = Color3.fromRGB(32, 28, 30)
        local kayu = Color3.fromRGB(60, 40, 30)
        local kakiT = math.max(tinggiDudukan - 1.0 - AT, 0.3)
        
        local rangka = buat(Vector3.new(4, 0.4, 1.8), dasar * CFrame.new(0, tinggiDudukan - 0.8, 0), kayu, Enum.Material.Wood)
        rangka.CastShadow = false
        
        local b = Instance.new("Seat")
        b.Name = "BangkuPiano"
        b.Size = Vector3.new(4, 0.6, 1.8)
        b.CFrame = dasar * CFrame.new(0, tinggiDudukan - 0.3, 0)
        b.Color = kulit
        b.Material = Enum.Material.Fabric
        b.Anchored = true
        b.TopSurface = Enum.SurfaceType.Smooth
        b.BottomSurface = Enum.SurfaceType.Smooth
        b.Parent = dunia
        
        for _, sx in ipairs({-1.7, 1.7}) do
            for _, sz in ipairs({-0.7, 0.7}) do
                buat(Vector3.new(0.3, kakiT, 0.3), dasar * CFrame.new(sx, AT + kakiT / 2, sz), kayu, Enum.Material.Wood)
            end
        end
    end
    
    -- Setengah panjang sebuah part searah vektor 'arah' (untuk part yang miring pun)
    local function setengah(p, arah)
        local c, s = p.CFrame, p.Size
        return 0.5 * (math.abs(c.RightVector:Dot(arah)) * s.X + math.abs(c.UpVector:Dot(arah)) * s.Y + math.abs(c.LookVector:Dot(arah)) * s.Z)
    end
    
    -- Kotak pembatas model sejajar sumbu dunia
    local function kotakDunia(m)
        local mn = Vector3.new(math.huge, math.huge, math.huge)
        local mx = Vector3.new(-math.huge, -math.huge, -math.huge)
        for _, d in ipairs(m:GetDescendants()) do
            if d:IsA("BasePart") then
                local e = Vector3.new(setengah(d, Vector3.new(1, 0, 0)), setengah(d, Vector3.new(0, 1, 0)), setengah(d, Vector3.new(0, 0, 1)))
                mn = Vector3.new(math.min(mn.X, d.Position.X - e.X), math.min(mn.Y, d.Position.Y - e.Y), math.min(mn.Z, d.Position.Z - e.Z))
                mx = Vector3.new(math.max(mx.X, d.Position.X + e.X), math.max(mx.Y, d.Position.Y + e.Y), math.max(mx.Z, d.Position.Z + e.Z))
            end
        end
        return mn, mx
    end
    
    -- Cari part tuts: dari nama, atau dari kelompok part kecil berukuran sama yang jumlahnya banyak
    local function kumpulTuts(piano)
        local semua = {}
        for _, d in ipairs(piano:GetDescendants()) do
            if d:IsA("BasePart") then
                table.insert(semua, d)
            end
        end
        local mn, mx = kotakDunia(piano)
        local terpanjang = math.max(mx.X - mn.X, mx.Z - mn.Z)
        
        local ber = {}
        for _, p in ipairs(semua) do
            local n = p.Name:lower()
            if (n:find("key") or n:find("tuts") or n:find("white") or n:find("black"))
                and math.max(p.Size.X, p.Size.Y, p.Size.Z) < terpanjang * 0.35 then
                table.insert(ber, p)
            end
        end
        if #ber >= 20 then
            return ber
        end
        
        local kelompok = {}
        for _, p in ipairs(semua) do
            local s = p.Size
            if math.max(s.X, s.Y, s.Z) < terpanjang * 0.35 then
                local kunci = string.format("%.2f_%.2f_%.2f", s.X, s.Y, s.Z)
                kelompok[kunci] = kelompok[kunci] or {}
                table.insert(kelompok[kunci], p)
            end
        end
        local terbaik
        for _, g in pairs(kelompok) do
            if #g >= 20 and (not terbaik or #g > #terbaik) then
                terbaik = g
            end
        end
        return terbaik
    end
    
    -- ===== PIANO =====
    local function ambilModelPiano()
        local piano = Instance.new("Model")
        piano.Name = "PianoAsli"
        local sumber = ServerStorage:FindFirstChild("PianoModel")
        or ServerStorage:FindFirstChild("PIANO V2.0")
        or workspace:FindFirstChild("PIANO V2.0")
        if sumber then
            for _, anak in ipairs(sumber:GetChildren()) do
                anak:Clone().Parent = piano
            end
            if sumber.Parent == workspace then
                sumber:Destroy()
            end
        else
            local ok, hasil = pcall(function()
                return InsertService:LoadAsset(ID_MODEL_PIANO)
            end)
            if ok and hasil then
                for _, anak in ipairs(hasil:GetChildren()) do
                    anak.Parent = piano
                end
                hasil:Destroy()
            else
                warn("Model piano belum ada. Pindahkan folder PIANO V2.0 ke ServerStorage (mode Edit). Detail:", hasil)
            end
        end
        if #piano:GetChildren() == 0 then
            piano:Destroy()
            return nil
        end
        return piano
    end
    
    local function pasangPianoModel()
        local piano = ambilModelPiano()
        if not piano then
            return false
        end
        
        if not PAKAI_BANGKU_BAWAAN then
            local hapus = {}
            for _, d in ipairs(piano:GetDescendants()) do
                if d.Name == "Bench" or d:IsA("Seat") or d:IsA("VehicleSeat") then
                    table.insert(hapus, d)
                end
            end
            for _, d in ipairs(hapus) do
                d:Destroy()
            end
        end
        
        bersihkanModel(piano)
        piano.Parent = dunia
        
        local tuts = kumpulTuts(piano)
        local adaTuts = tuts ~= nil and #tuts >= 12
        local himpunan = {}
        if adaTuts then
            for _, p in ipairs(tuts) do
                himpunan[p] = true
            end
        end
        
        -- 1) Luruskan: cari arah depan piano (sisi tempat tuts berada) lalu putar supaya menghadap +Z
        local fx, fz = 0, 1
        if adaTuts then
            local kx, kz = 0, 0
            for _, p in ipairs(tuts) do
                kx += p.Position.X
                kz += p.Position.Z
            end
            kx /= #tuts
            kz /= #tuts
            local sxx, szz, sxz = 0, 0, 0
            for _, p in ipairs(tuts) do
                local dx, dz = p.Position.X - kx, p.Position.Z - kz
                sxx += dx * dx
                szz += dz * dz
                sxz += dx * dz
            end
            local phi = 0.5 * math.atan2(2 * sxz, sxx - szz) -- arah baris tuts
            local nx, nz = -math.sin(phi), math.cos(phi)      -- tegak lurus baris = depan/belakang
            local mx, mz, mb = 0, 0, 0
            for _, d in ipairs(piano:GetDescendants()) do
                if d:IsA("BasePart") and not himpunan[d] then
                    local v = d.Size.X * d.Size.Y * d.Size.Z
                    mx += d.Position.X * v
                    mz += d.Position.Z * v
                    mb += v
                end
            end
            if mb > 0 then
                mx /= mb
                mz /= mb
            else
                mx, mz = kx, kz
            end
            if (kx - mx) * nx + (kz - mz) * nz < 0 then
                nx, nz = -nx, -nz
            end
            fx, fz = nx, nz
        end
        local radArah = math.rad(ARAH_PIANO)
        local theta = -math.atan2(fx, fz) + radArah
        local pv = piano:GetPivot()
        local pp = pv.Position
        piano:PivotTo(CFrame.new(pp) * CFrame.Angles(0, theta, 0) * CFrame.new(-pp) * pv)
        local hadap = Vector3.new(math.sin(radArah), 0, math.cos(radArah))
        
        -- 2) Skala
        local mn0, mx0 = kotakDunia(piano)
        local terpanjang = math.max(mx0.X - mn0.X, mx0.Z - mn0.Z)
        if terpanjang > 0 then
            pcall(function()
                piano:ScaleTo(piano:GetScale() * PIANO_UKURAN / terpanjang)
            end)
        end
        
        -- ukuran tuts: pusat, tepi depan, tinggi permukaan
        local function statTuts()
            if not adaTuts then
                local mn, mx = kotakDunia(piano)
                local depan = math.abs(hadap.X) * (mx.X - mn.X) / 2 + math.abs(hadap.Z) * (mx.Z - mn.Z) / 2
                return (mn.X + mx.X) / 2, (mn.Z + mx.Z) / 2, depan, nil
            end
            local kx, kz = 0, 0
            for _, p in ipairs(tuts) do
                kx += p.Position.X
                kz += p.Position.Z
            end
            kx /= #tuts
            kz /= #tuts
            local depan = -math.huge
            local atas = {}
            for _, p in ipairs(tuts) do
                local rel = Vector3.new(p.Position.X - kx, 0, p.Position.Z - kz)
                depan = math.max(depan, rel:Dot(hadap) + setengah(p, hadap))
                table.insert(atas, p.Position.Y + setengah(p, Vector3.new(0, 1, 0)))
            end
            table.sort(atas)
            return kx, kz, depan, atas[math.ceil(#atas / 2)]
        end
        
        -- 3) Letakkan: tengah tuts tepat di PIANO_POS, dasar piano di permukaan dek
        local kx, kz = statTuts()
        local mn1 = kotakDunia(piano)
        piano:TranslateBy(Vector3.new(PIANO_POS.X - kx, AT + 0.1 - mn1.Y, PIANO_POS.Z - kz))
        
        -- 4) Kursi: di tengah tuts, di depan tepi tuts, tinggi menyesuaikan tuts
        local tx, tz, depan, yTuts = statTuts()
        local dudukX = tx + hadap.X * (depan + BANGKU_JARAK) + BANGKU_GESER.X
        local dudukZ = tz + hadap.Z * (depan + BANGKU_JARAK) + BANGKU_GESER.Z
        local tinggiDudukan = math.max((yTuts or (AT + 3.2)) - 1.3 + BANGKU_GESER.Y, AT + 1.3)
        
        local dipakai = false
        if PAKAI_BANGKU_BAWAAN then
            local s = piano:FindFirstChildWhichIsA("Seat", true)
            if s then
                s.Name = "BangkuPiano"
                s.Disabled = false
                dipakai = true
            end
        end
        if not dipakai then
            buatBangku(dudukX, dudukZ, tinggiDudukan, hadap)
        end
        if not adaTuts then
            warn("[Peta] tuts piano tidak terdeteksi otomatis; kursi memakai perkiraan. Atur ARAH_PIANO / BANGKU_GESER bila perlu.")
        end
        return true
    end
    
    local function pasangPianoCadangan()
        local PUTIH = 15
        local LEBAR = 1.2
        local lebarAlas = PUTIH * LEBAR + 1
        local hitamPiano = Color3.fromRGB(20, 20, 20)
        local px, pz = PIANO_POS.X, PIANO_POS.Z
        
        buat(Vector3.new(lebarAlas, 2, 6), CFrame.new(px, AT + 1, pz - 1.5), hitamPiano)
        buat(Vector3.new(lebarAlas, 5, 2), CFrame.new(px, AT + 3.4, pz - 4), hitamPiano)
        
        local awalX = px - (PUTIH - 1) * LEBAR / 2
        for i = 0, PUTIH - 1 do
            buat(Vector3.new(1.1, 0.4, 5), CFrame.new(awalX + i * LEBAR, AT + 2.2, pz), Color3.new(1, 1, 1))
        end
        for _, n in ipairs({1, 2, 4, 5, 6, 8, 9, 11, 12, 13}) do
            buat(Vector3.new(0.7, 0.9, 3), CFrame.new(awalX + (n - 1) * LEBAR + LEBAR / 2, AT + 2.45, pz - 1), Color3.new(0.05, 0.05, 0.05))
        end
        buatBangku(px, pz + 2.5 + BANGKU_JARAK, AT + 1.3, Vector3.new(0, 0, 1))
    end
    
    aman("piano", function()
        if not pasangPianoModel() then
            pasangPianoCadangan()
        end
    end)
    
    langkah = "selesai bagian 2"
end

local ok, err = pcall(bangunDunia)
if not ok then
    warn("Gagal membangun dunia (Bagian 2) pada langkah '" .. langkah .. "':", err)
end
dunia:SetAttribute("Bagian2", true) -- selalu diberi tanda agar Peta3 & Alam tidak macet
