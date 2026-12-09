-- Script biasa: taruh di ServerScriptService. Beri nama "ScriptServer_Fitur".
-- 1) Daftar server + pindah server   2) Item "Sayap" untuk terbang
-- Daftar server & pindah server HANYA bekerja di game yang sudah dipublikasikan (bukan di Studio).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local CollectionService = game:GetService("CollectionService")
 
local function remoteBaru(kelas, nama)
    local lama = ReplicatedStorage:FindFirstChild(nama)
    if lama then
        lama:Destroy()
    end
    local r = Instance.new(kelas)
    r.Name = nama
    r.Parent = ReplicatedStorage
    return r
end
 
local mintaDaftar = remoteBaru("RemoteFunction", "DaftarServer")
local pindah = remoteBaru("RemoteEvent", "PindahServer")
 
-- ===================== DAFTAR SERVER =====================
local UMUR = 90 -- detik; server yang mati otomatis hilang dari daftar
local peta = MemoryStoreService:GetSortedMap("DaftarServerPublik")
local bisaDidaftar = game.JobId ~= "" and game.PrivateServerId == ""
local waktuMulai = os.time()
 
local function laporkan()
    if not bisaDidaftar then
        return
    end
    local pemain = {}
    for _, p in ipairs(Players:GetPlayers()) do
        table.insert(pemain, {id = p.UserId, nama = p.DisplayName})
    end
    local ok, err = pcall(function()
        peta:SetAsync(game.JobId, {mulai = waktuMulai, maks = Players.MaxPlayers, pemain = pemain}, UMUR)
    end)
    if not ok then
        warn("[Server] gagal melapor: " .. tostring(err))
    end
end
 
task.spawn(function()
    while true do
        laporkan()
        task.wait(30)
    end
end)
Players.PlayerAdded:Connect(function()
    task.delay(2, laporkan)
end)
Players.PlayerRemoving:Connect(function()
    task.delay(2, laporkan)
end)
game:BindToClose(function()
    if bisaDidaftar then
        pcall(function()
            peta:RemoveAsync(game.JobId)
        end)
    end
end)
 
local function ambilServer()
    local ok, isi = pcall(function()
        return peta:GetRangeAsync(Enum.SortDirection.Ascending, 50)
    end)
    if not ok then
        warn("[Server] gagal membaca daftar: " .. tostring(isi))
        return nil
    end
    table.sort(isi, function(a, b)
        return a.value.mulai < b.value.mulai
    end)
    return isi
end
 
local terakhirMinta = {}
mintaDaftar.OnServerInvoke = function(p)
    if terakhirMinta[p] and os.clock() - terakhirMinta[p] < 3 then
        return nil, "Tunggu sebentar, lalu coba lagi."
    end
    terakhirMinta[p] = os.clock()
    if not bisaDidaftar then
        return nil, "Daftar server hanya ada di server publik game yang sudah dipublikasikan."
    end
    local isi = ambilServer()
    if not isi then
        return nil, "Daftar server belum bisa dimuat."
    end
    local hasil = {}
    for nomor, s in ipairs(isi) do
        local nama, teman = {}, {}
        for _, o in ipairs(s.value.pemain) do
            local ok, kawan = pcall(function()
                return p:IsFriendsWith(o.id)
            end)
            if ok and kawan then
                table.insert(teman, o.nama)
            else
                table.insert(nama, o.nama)
            end
        end
        table.insert(hasil, {
        nomor = nomor, id = s.key, isi = #s.value.pemain, maks = s.value.maks,
        nama = nama, teman = teman, ini = s.key == game.JobId,
        })
    end
    return hasil
end
 
pindah.OnServerEvent:Connect(function(p, jobId)
    if typeof(jobId) ~= "string" or jobId == game.JobId then
        return
    end
    if not bisaDidaftar then
        pindah:FireClient(p, "Pindah server hanya bisa di game yang sudah dipublikasikan (bukan di Studio).")
        return
    end
    local ada = false
    for _, s in ipairs(ambilServer() or {}) do
        if s.key == jobId then
            ada = true
        end
    end
    if not ada then
        pindah:FireClient(p, "Server itu sudah tutup.")
        return
    end
    local opsi = Instance.new("TeleportOptions")
    opsi.ServerInstanceId = jobId
    local ok, err = pcall(function()
        TeleportService:TeleportAsync(game.PlaceId, {p}, opsi)
    end)
    if not ok then
        warn("[Server] gagal pindah: " .. tostring(err))
        pindah:FireClient(p, "Gagal pindah server.")
    end
end)
 
TeleportService.TeleportInitFailed:Connect(function(p)
    pindah:FireClient(p, "Gagal pindah. Server mungkin penuh.")
end)
 
Players.PlayerRemoving:Connect(function(p)
    terakhirMinta[p] = nil
end)
 
-- ===================== SAYAP =====================
local function bagian(ukuran, cf, warna, induk)
    local p = Instance.new("Part")
    p.Size = ukuran
    p.CFrame = cf
    p.Color = warna
    p.Material = Enum.Material.SmoothPlastic
    p.CanCollide = false
    p.CanTouch = false
    p.CanQuery = false
    p.CastShadow = false
    p.Massless = true
    p.Parent = induk
    return p
end
 
local function pasangSayap(char)
    local badan = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
    if not badan then
        return
    end
    local model = Instance.new("Model")
    model.Name = "SayapTerbang"
    for _, sisi in ipairs({-1, 1}) do
        local c0 = CFrame.new(sisi * 0.35, 0.4, 0.65)
        local poros = bagian(Vector3.new(0.2, 0.2, 0.2), badan.CFrame * c0, Color3.new(1, 1, 1), model)
        poros.Transparency = 1
        local m = Instance.new("Motor6D")
        m.Name = "Engsel"
        m.Part0 = badan
        m.Part1 = poros
        m.C0 = c0
        m:SetAttribute("Sisi", sisi)
        m:SetAttribute("C0Awal", c0)
        m.Parent = poros
        CollectionService:AddTag(m, "EngselSayap")
 
        -- tiga lapis bulu: panjang di bawah, pendek di atas
        local lapis = {
        {jumlah = 7, panjang = 3.6, z = 0.1, warna = Color3.fromRGB(150, 205, 255)},
        {jumlah = 6, panjang = 2.5, z = 0.18, warna = Color3.fromRGB(205, 232, 255)},
        {jumlah = 5, panjang = 1.5, z = 0.26, warna = Color3.fromRGB(255, 255, 255)},
        }
        for _, l in ipairs(lapis) do
            for i = 1, l.jumlah do
                local f = (i - 1) / (l.jumlah - 1)
                local sudut = math.rad(55 - f * 115) -- dari atas-luar ke bawah
                local panjang = l.panjang * (1 - f * 0.35)
                local arah = Vector3.new(sisi * math.cos(sudut), math.sin(sudut), 0)
                local pusat = arah * (panjang / 2 + 0.2) + Vector3.new(0, 0, l.z + i * 0.012)
                local bulu = bagian(Vector3.new(panjang, 0.55, 0.08),
                poros.CFrame * CFrame.new(pusat) * CFrame.Angles(0, 0, math.atan2(arah.Y, arah.X)), l.warna, model)
                local mesh = Instance.new("SpecialMesh")
                mesh.MeshType = Enum.MeshType.Sphere
                mesh.Parent = bulu
                local w = Instance.new("WeldConstraint")
                w.Part0 = poros
                w.Part1 = bulu
                w.Parent = bulu
            end
        end
    end
    model.Parent = char
end
 
local statusTerbang = remoteBaru("RemoteEvent", "StatusTerbang")
statusTerbang.OnServerEvent:Connect(function(p, aktif)
    local char = p.Character
    if char and typeof(aktif) == "boolean" then
        -- dibaca semua client untuk menjalankan animasi terbang
        char:SetAttribute("Terbang", aktif and char:FindFirstChild("SayapTerbang") ~= nil)
    end
end)
 
local function beriItemSayap(p)
    local tas = p:WaitForChild("Backpack", 10)
    if not tas or tas:FindFirstChild("Sayap") then
        return
    end
    local alat = Instance.new("Tool")
    alat.Name = "Sayap"
    alat.ToolTip = "Pakai / lepas sayap"
    alat.RequiresHandle = false
    alat.CanBeDropped = false
    -- memilih item = pakai atau lepas, lalu tangan kosong lagi (bisa sambil pegang toples)
    alat.Equipped:Connect(function()
        local char = p.Character
        if not char then
            return
        end
        local ada = char:FindFirstChild("SayapTerbang")
        if ada then
            ada:Destroy()
            char:SetAttribute("Terbang", false)
        else
            pasangSayap(char)
        end
        task.wait(0.1)
        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum then
            hum:UnequipTools()
        end
    end)
    alat.Parent = tas
end
 
local function pemainMasuk(p)
    p.CharacterAdded:Connect(function()
        task.wait(0.8)
        beriItemSayap(p)
    end)
    if p.Character then
        task.spawn(beriItemSayap, p)
    end
end
Players.PlayerAdded:Connect(pemainMasuk)
for _, p in ipairs(Players:GetPlayers()) do
    task.spawn(pemainMasuk, p)
end

