-- LocalScript: taruh di StarterPlayer > StarterPlayerScripts. Beri nama "LocalScript_AdminTitle".
-- Mengurus:6
-- 1) Overhead BillboardGui Title 2 Tingkat di atas kepala (Custom Title besar + Sub-Title pemberian mis. "Pianis" lebih kecil di bawahnya)
-- 2) 10 Font gaya berbeda untuk Custom Title
-- 3) Panel Admin 🛡️ + Editor Title Custom ✨ (hanya muncul jika Admin atau sudah diberi izin Admin)
 
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
 
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
 
local remotes = ReplicatedStorage:WaitForChild("DanauRemotes", 20)
local adminAction = remotes:WaitForChild("AdminAction")
local adminFeedback = remotes:WaitForChild("AdminFeedback")
local saveCustomTitle = remotes:WaitForChild("SaveCustomTitle")
local globalAnnounce = remotes:WaitForChild("GlobalAnnounce")
local adminFetchPlayers = remotes:WaitForChild("AdminFetchPlayers")

-- Remote pengaturan Luck Fishing global (ditampilkan di dalam Panel Admin).
local luckFolder = ReplicatedStorage:WaitForChild("LX_LuckFishing", 20)
local luckRemote = luckFolder and luckFolder:WaitForChild("Aksi", 10)
 
-- ===== 10 FONT BERBEDA =====
local FONTS = {
{id = "GothamBlack", nama = "Gotham Black (Tegas)", enum = Enum.Font.GothamBlack},
{id = "Antique", nama = "Antique (Klasik)", enum = Enum.Font.Antique},
{id = "IndieFlower", nama = "Indie Flower (Tulis Tangan)", enum = Enum.Font.IndieFlower},
{id = "Arcade", nama = "Arcade (Pixel Retro)", enum = Enum.Font.Arcade},
{id = "Bangers", nama = "Bangers (Komik)", enum = Enum.Font.Bangers},
{id = "Code", nama = "Code (Monospace)", enum = Enum.Font.Code},
{id = "FredokaOne", nama = "Fredoka One (Bulat)", enum = Enum.Font.FredokaOne},
{id = "Oswald", nama = "Oswald (Ramping)", enum = Enum.Font.Oswald},
{id = "SciFi", nama = "Sci-Fi (Futuristik)", enum = Enum.Font.SciFi},
{id = "Fondamento", nama = "Fondamento (Kaligrafi)", enum = Enum.Font.Fondamento},
}
local FONT_MAP = {}
for _, f in ipairs(FONTS) do
    FONT_MAP[f.id] = f.enum
end
 
local WARNA_PRESET = {
{nama = "Emas", rgb = {255, 225, 140}},
{nama = "Putih", rgb = {255, 255, 255}},
{nama = "Biru Langit", rgb = {125, 211, 252}},
{nama = "Merah Muda", rgb = {244, 114, 182}},
{nama = "Hijau Mint", rgb = {110, 231, 183}},
{nama = "Ungu Neon", rgb = {216, 180, 254}},
{nama = "Oranye Senja", rgb = {251, 146, 60}},
{nama = "Merah Crimson", rgb = {248, 113, 113}},
}
 
local SUBTITLES = {"Pianis", "VIP", "Co-Admin", "Penjaga Danau", "Pelawak Jahil", "Sultan Senja"}
local SPECIAL_ITEMS = {"Basoka", "Panci", "SarungTinju", "Balon"}
 
local SUBTITLE_COLOR3 = {
["Pianis"] = Color3.fromRGB(125, 211, 252),
["VIP"] = Color3.fromRGB(253, 224, 71),
["Co-Admin"] = Color3.fromRGB(110, 231, 183),
["Penjaga Danau"] = Color3.fromRGB(167, 243, 208),
["Pelawak Jahil"] = Color3.fromRGB(252, 165, 165),
["Sultan Senja"] = Color3.fromRGB(253, 186, 116),
}
 
local function parseSubTitles(subStr)
    local parts = {}
    for part in string.gmatch(tostring(subStr or ""), "[^|]+") do
        local trimmed = part:match("^%s*(.-)%s*$")
        if trimmed and trimmed ~= "" then
            table.insert(parts, trimmed)
        end
    end
    return parts
end
 
-- Nama pemain + level mancing di sebelah kanannya: "RanG Lvl 4"
local function levelPemain(p)
    local ls = p:FindFirstChild("leaderstats")
    local lv = ls and ls:FindFirstChild("Level")
    return lv and lv.Value or nil
end
local function namaDenganLevel(p)
    local nama = p.DisplayName:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")
    local lv = levelPemain(p)
    if not lv then
        return nama
    end
    return nama .. ' <font color="#FFD166">Lvl ' .. lv .. "</font>"
end
local function segarkanNama(p)
    local char = p.Character
    local head = char and char:FindFirstChild("Head")
    local bb = head and head:FindFirstChild("TitleKepala")
    local lbl = bb and bb:FindFirstChild("NamaPemain")
    if lbl then
        lbl.Text = namaDenganLevel(p)
    end
end

-- ===== OVERHEAD TITLE DI ATAS KEPALA (UKURAN DIKUNCI KE SKALA 3D AVATAR) =====
local function refreshOverhead(targetPlayer)
    local char = targetPlayer.Character
    if not char then
        return
    end
    local head = char:FindFirstChild("Head")
    local hum = char:FindFirstChildOfClass("Humanoid")
    if hum then
        hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
    end
    if not head then
        return
    end
    
    local old = head:FindFirstChild("TitleKepala")
    if old then
        old:Destroy()
    end
    if targetPlayer:GetAttribute("IsInvisible") == true and targetPlayer ~= player then
        return
    end
    
    local customTitle = tostring(targetPlayer:GetAttribute("CustomTitle") or "")
    local fontId = tostring(targetPlayer:GetAttribute("CustomTitleFont") or "GothamBlack")
    local titleColor = targetPlayer:GetAttribute("CustomTitleColor")
    if typeof(titleColor) ~= "Color3" then
        titleColor = Color3.fromRGB(255, 225, 140)
    end
    local subTitle = tostring(targetPlayer:GetAttribute("SubTitles") or targetPlayer:GetAttribute("SubTitle") or "")
    local adminRank = tonumber(targetPlayer:GetAttribute("AdminRank") or 0) or 0
    
    -- Fallback otomatis untuk Admin bila belum menulis teks custom
    local barisUtama = customTitle
    if barisUtama == "" and adminRank >= 2 then
        barisUtama = "Owner"
    elseif barisUtama == "" and adminRank == 1 then
        barisUtama = "Admin"
    end
    
    -- Ukuran berbasis STUD (Scale, Offset = 0) agar ukuran title selalu pas dengan Avatar & TIDAK membesar saat zoom out!
    local bb = Instance.new("BillboardGui")
    bb.Name = "TitleKepala"
    bb.Adornee = head
    bb.AlwaysOnTop = false
    bb.MaxDistance = 58 -- Hilang otomatis jika terlalu jauh
    bb.Size = UDim2.new(5.6, 0, 1.7, 0)
    bb.StudsOffset = Vector3.new(0, 2.15, 0)
    bb.Parent = head
    
    local list = Instance.new("UIListLayout")
    list.HorizontalAlignment = Enum.HorizontalAlignment.Center
    list.VerticalAlignment = Enum.VerticalAlignment.Bottom
    list.Padding = UDim.new(0.02, 0)
    list.SortOrder = Enum.SortOrder.LayoutOrder
    list.Parent = bb
    
    local function addSizeConstraint(lbl, maxPx)
        local c = Instance.new("UITextSizeConstraint")
        c.MinTextSize = 3
        c.MaxTextSize = maxPx
        c.Parent = lbl
    end
    
    if barisUtama ~= "" then
        local lblCustom = Instance.new("TextLabel")
        lblCustom.Name = "CustomTitle"
        lblCustom.LayoutOrder = 1
        lblCustom.Size = UDim2.new(1, 0, 0.42, 0)
        lblCustom.BackgroundTransparency = 1
        lblCustom.Text = barisUtama
        lblCustom.Font = FONT_MAP[fontId] or Enum.Font.GothamBlack
        lblCustom.TextScaled = true
        lblCustom.TextColor3 = titleColor
        lblCustom.TextStrokeTransparency = 0.15
        lblCustom.TextStrokeColor3 = Color3.new(0, 0, 0)
        lblCustom.Parent = bb
        addSizeConstraint(lblCustom, 30)
    end
    
    local subList = parseSubTitles(subTitle)
    if #subList > 0 then
        if #subList == 1 then
            local only = subList[1]
            local lblSub = Instance.new("TextLabel")
            lblSub.Name = "SubTitle"
            lblSub.LayoutOrder = 2
            lblSub.Size = UDim2.new(1, 0, 0.27, 0)
            lblSub.BackgroundTransparency = 1
            lblSub.Text = only
            lblSub.Font = Enum.Font.GothamBold
            lblSub.TextScaled = true
            lblSub.TextColor3 = SUBTITLE_COLOR3[only] or Color3.fromRGB(253, 224, 71)
            lblSub.TextStrokeTransparency = 0.2
            lblSub.TextStrokeColor3 = Color3.new(0, 0, 0)
            lblSub.Parent = bb
            addSizeConstraint(lblSub, 19)
        else
            local row = Instance.new("Frame")
            row.Name = "SubTitleRow"
            row.LayoutOrder = 2
            row.Size = UDim2.new(1, 0, 0.27, 0)
            row.BackgroundTransparency = 1
            row.Parent = bb
            
            local rLayout = Instance.new("UIListLayout")
            rLayout.FillDirection = Enum.FillDirection.Horizontal
            rLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
            rLayout.VerticalAlignment = Enum.VerticalAlignment.Center
            rLayout.SortOrder = Enum.SortOrder.LayoutOrder
            rLayout.Parent = row
            
            local totalChars = 0
            for i, s in ipairs(subList) do
                totalChars += #s
                if i > 1 then
                    totalChars += 3
                end
            end
            totalChars = math.max(totalChars, 6)
            
            local order = 1
            for i, s in ipairs(subList) do
                if i > 1 then
                    local sep = Instance.new("TextLabel")
                    sep.LayoutOrder = order
                    order += 1
                    sep.Size = UDim2.new(2.2 / totalChars, 0, 1, 0)
                    sep.BackgroundTransparency = 1
                    sep.Text = "|"
                    sep.Font = Enum.Font.GothamBold
                    sep.TextScaled = true
                    sep.TextColor3 = Color3.fromRGB(160, 175, 198)
                    sep.TextStrokeTransparency = 0.25
                    sep.TextStrokeColor3 = Color3.new(0, 0, 0)
                    sep.Parent = row
                    addSizeConstraint(sep, 17)
                end
                local seg = Instance.new("TextLabel")
                seg.LayoutOrder = order
                order += 1
                seg.Size = UDim2.new(math.max(2, #s) / totalChars, 0, 1, 0)
                seg.BackgroundTransparency = 1
                seg.Text = s
                seg.Font = Enum.Font.GothamBold
                seg.TextScaled = true
                seg.TextColor3 = SUBTITLE_COLOR3[s] or Color3.fromRGB(253, 224, 71)
                seg.TextStrokeTransparency = 0.2
                seg.TextStrokeColor3 = Color3.new(0, 0, 0)
                seg.Parent = row
                addSizeConstraint(seg, 18)
            end
        end
    end
    
    local lblName = Instance.new("TextLabel")
    lblName.Name = "NamaPemain"
    lblName.LayoutOrder = 3
    lblName.Size = UDim2.new(1, 0, 0.22, 0)
    lblName.BackgroundTransparency = 1
    lblName.RichText = true
    lblName.Text = namaDenganLevel(targetPlayer)
    lblName.Font = Enum.Font.GothamSemibold
    lblName.TextScaled = true
    lblName.TextColor3 = Color3.fromRGB(235, 240, 248)
    lblName.TextStrokeTransparency = 0.3
    lblName.TextStrokeColor3 = Color3.new(0, 0, 0)
    lblName.Parent = bb
    addSizeConstraint(lblName, 16)
end
 
local function hookPlayerOverhead(p)
    local function onChar(char)
        char:WaitForChild("Head", 10)
        task.wait(0.15)
        refreshOverhead(p)
    end
    p.CharacterAdded:Connect(onChar)
    if p.Character then
        task.spawn(onChar, p.Character)
    end
    -- level mancing berubah (leaderstats dibuat server setelah pemain masuk)
    task.spawn(function()
        local ls = p:WaitForChild("leaderstats", 30)
        local lv = ls and ls:WaitForChild("Level", 30)
        if lv then
            lv:GetPropertyChangedSignal("Value"):Connect(function()
                segarkanNama(p)
            end)
            segarkanNama(p)
        end
    end)
    for _, attr in ipairs({"CustomTitle", "CustomTitleFont", "CustomTitleColor", "SubTitle", "SubTitles", "AdminRank", "IsInvisible"}) do
        p:GetAttributeChangedSignal(attr):Connect(function()
            refreshOverhead(p)
        end)
    end
end
 
Players.PlayerAdded:Connect(hookPlayerOverhead)
for _, p in ipairs(Players:GetPlayers()) do
    hookPlayerOverhead(p)
end
 
-- ===== GUI ADMIN & TITLE =====
local GELAP = Color3.fromRGB(18, 20, 26)
local ABU = Color3.fromRGB(38, 42, 52)
local AKSEN = Color3.fromRGB(214, 140, 60)
local AKTIF_HIJAU = Color3.fromRGB(38, 122, 82)
local AKTIF_BIRU = Color3.fromRGB(46, 108, 168)
local AKTIF_EMAS = Color3.fromRGB(178, 122, 34)
local AKTIF_UNGU = Color3.fromRGB(112, 62, 160)
 
local oldGui = playerGui:FindFirstChild("AdminTitleGui")
if oldGui then
    oldGui:Destroy()
end
 
local gui = Instance.new("ScreenGui")
gui.Name = "AdminTitleGui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.DisplayOrder = 14
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui
 
local function corner(o, r)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, r or 8)
    c.Parent = o
end
 
-- Toast notifikasi Admin & Pengumuman Global
local toastLbl = Instance.new("TextLabel")
toastLbl.AnchorPoint = Vector2.new(0.5, 0)
toastLbl.Position = UDim2.new(0.5, 0, 0, 8)
toastLbl.Size = UDim2.new(0.84, 0, 0, 38)
toastLbl.BackgroundColor3 = Color3.fromRGB(22, 26, 36)
toastLbl.BackgroundTransparency = 0.08
toastLbl.TextColor3 = Color3.new(1, 1, 1)
toastLbl.Font = Enum.Font.GothamBold
toastLbl.TextSize = 13
toastLbl.TextWrapped = true
toastLbl.Visible = false
toastLbl.Parent = gui
corner(toastLbl, 10)
local toastLim = Instance.new("UISizeConstraint")
toastLim.MaxSize = Vector2.new(390, 48)
toastLim.Parent = toastLbl
 
local announceBanner = Instance.new("TextLabel")
announceBanner.AnchorPoint = Vector2.new(0.5, 0)
announceBanner.Position = UDim2.new(0.5, 0, 0, 10)
announceBanner.Size = UDim2.new(0.88, 0, 0, 48)
announceBanner.BackgroundColor3 = Color3.fromRGB(180, 92, 28)
announceBanner.TextColor3 = Color3.new(1, 1, 1)
announceBanner.Font = Enum.Font.GothamBlack
announceBanner.TextSize = 14
announceBanner.TextWrapped = true
announceBanner.Visible = false
announceBanner.Parent = gui
corner(announceBanner, 12)
local annLim = Instance.new("UISizeConstraint")
annLim.MaxSize = Vector2.new(500, 60)
annLim.Parent = announceBanner
 
local toastId = 0
local function showToast(ok, msg)
    toastId += 1
    local cur = toastId
    toastLbl.Text = (ok and "✓ " or "⚠ ") .. tostring(msg)
    toastLbl.BackgroundColor3 = ok and Color3.fromRGB(24, 62, 46) or Color3.fromRGB(96, 34, 34)
    toastLbl.Visible = true
    task.delay(3.5, function()
        if toastId == cur then
            toastLbl.Visible = false
        end
    end)
end
 
adminFeedback.OnClientEvent:Connect(showToast)
globalAnnounce.OnClientEvent:Connect(function(sender, msg)
    announceBanner.Text = "📢 " .. tostring(sender) .. ": " .. tostring(msg)
    announceBanner.Visible = true
    task.delay(6, function()
        announceBanner.Visible = false
    end)
end)
 
-- Tombol kanan atas di FiturAtasGui (-268 untuk Admin, -320 untuk Custom Title jika diizinkan)
local btnAdmin, btnTitle
task.spawn(function()
    local guiAtas = playerGui:WaitForChild("FiturAtasGui", 20)
    if not guiAtas then
        return
    end
    local function makeTopBtn(icon, offsetX)
        local b = Instance.new("TextButton")
        b.AnchorPoint = Vector2.new(1, 1)
        b.Position = UDim2.new(1, offsetX, 1, -2)
        b.Size = UDim2.new(0, 44, 0, 44)
        b.BackgroundColor3 = Color3.fromRGB(18, 18, 21)
        b.BackgroundTransparency = 0.08
        b.BorderSizePixel = 0
        b.Text = icon
        b.TextSize = 21
        b.TextColor3 = Color3.new(1, 1, 1)
        b.Visible = false
        b.Parent = guiAtas
        corner(b, 999)
        return b
    end
    btnAdmin = makeTopBtn("🛡️", -268)
    btnTitle = makeTopBtn("✨", -320)
    
    local bukaMenu = player:FindFirstChild("BukaMenu") or player:WaitForChild("BukaMenu", 10)
    local function syncVisibility()
        local rank = tonumber(player:GetAttribute("AdminRank") or 0) or 0
        local canTitle = player:GetAttribute("CanCustomTitle") == true or rank >= 1
        btnAdmin.Visible = rank >= 1
        btnTitle.Visible = canTitle
    end
    syncVisibility()
    player:GetAttributeChangedSignal("AdminRank"):Connect(syncVisibility)
    player:GetAttributeChangedSignal("CanCustomTitle"):Connect(syncVisibility)
    
    btnAdmin.Activated:Connect(function()
        if bukaMenu then
            bukaMenu.Value = (bukaMenu.Value == "admin") and "" or "admin"
        end
    end)
    btnTitle.Activated:Connect(function()
        if bukaMenu then
            bukaMenu.Value = (bukaMenu.Value == "title") and "" or "title"
        end
    end)
end)
 
-- ===== PANEL EDITOR CUSTOM TITLE (10 FONT + WARNA + SCROLL RESPONSIF HP/PC) =====
local panelTitle = Instance.new("Frame")
panelTitle.AnchorPoint = Vector2.new(1, 0)
panelTitle.Position = UDim2.new(1, -10, 0, 6)
panelTitle.Size = UDim2.new(0, 320, 0.82, 0)
panelTitle.BackgroundColor3 = GELAP
panelTitle.BackgroundTransparency = 0.05
panelTitle.Visible = false
panelTitle.Active = true
panelTitle.Parent = gui
corner(panelTitle, 12)
local titleSizeLimit = Instance.new("UISizeConstraint")
titleSizeLimit.MaxSize = Vector2.new(340, 440)
titleSizeLimit.MinSize = Vector2.new(240, 180)
titleSizeLimit.Parent = panelTitle
 
local titleHeader = Instance.new("TextLabel")
titleHeader.Size = UDim2.new(1, -50, 0, 30)
titleHeader.Position = UDim2.new(0, 12, 0, 6)
titleHeader.BackgroundTransparency = 1
titleHeader.Text = "✨ Edit Title Custom"
titleHeader.TextColor3 = Color3.fromRGB(255, 225, 140)
titleHeader.Font = Enum.Font.GothamBold
titleHeader.TextSize = 15
titleHeader.TextXAlignment = Enum.TextXAlignment.Left
titleHeader.Parent = panelTitle
 
local btnCloseTitle = Instance.new("TextButton")
btnCloseTitle.AnchorPoint = Vector2.new(1, 0)
btnCloseTitle.Position = UDim2.new(1, -8, 0, 6)
btnCloseTitle.Size = UDim2.new(0, 28, 0, 28)
btnCloseTitle.BackgroundColor3 = ABU
btnCloseTitle.Text = "✕"
btnCloseTitle.TextColor3 = Color3.new(1, 1, 1)
btnCloseTitle.Font = Enum.Font.GothamBold
btnCloseTitle.TextSize = 13
btnCloseTitle.Parent = panelTitle
corner(btnCloseTitle, 6)
btnCloseTitle.Activated:Connect(function()
    local bukaMenu = player:FindFirstChild("BukaMenu")
    if bukaMenu then
        bukaMenu.Value = ""
    end
end)
 
local inputTitle = Instance.new("TextBox")
inputTitle.Position = UDim2.new(0, 12, 0, 40)
inputTitle.Size = UDim2.new(1, -24, 0, 34)
inputTitle.BackgroundColor3 = ABU
inputTitle.TextColor3 = Color3.fromRGB(255, 225, 140)
inputTitle.Font = Enum.Font.GothamBlack
inputTitle.TextSize = 15
inputTitle.PlaceholderText = "Tulis Title Custom (maks 24 huruf)..."
inputTitle.Text = ""
inputTitle.ClearTextOnFocus = false
inputTitle.Parent = panelTitle
corner(inputTitle, 8)
 
local selectedFont = "GothamBlack"
local selectedColor = {255, 225, 140}
 
-- ScrollingFrame membungkus 10 Font + 8 Pilihan Warna agar tombol Simpan SELALU terlihat di HP!
local editorScroll = Instance.new("ScrollingFrame")
editorScroll.Position = UDim2.new(0, 12, 0, 82)
editorScroll.Size = UDim2.new(1, -24, 1, -134)
editorScroll.BackgroundTransparency = 1
editorScroll.BorderSizePixel = 0
editorScroll.ScrollBarThickness = 4
editorScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
editorScroll.CanvasSize = UDim2.new()
editorScroll.Parent = panelTitle
local editorLayout = Instance.new("UIListLayout")
editorLayout.Padding = UDim.new(0, 6)
editorLayout.SortOrder = Enum.SortOrder.LayoutOrder
editorLayout.Parent = editorScroll
 
local fontLabel = Instance.new("TextLabel")
fontLabel.LayoutOrder = 1
fontLabel.Size = UDim2.new(1, -6, 0, 18)
fontLabel.BackgroundTransparency = 1
fontLabel.Text = "Pilih Gaya Font (10 Font Berbeda):"
fontLabel.TextColor3 = Color3.fromRGB(165, 180, 205)
fontLabel.Font = Enum.Font.GothamBold
fontLabel.TextSize = 11
fontLabel.TextXAlignment = Enum.TextXAlignment.Left
fontLabel.Parent = editorScroll
 
local fontButtons = {}
local colorStrokes = {}
 
local function colorsMatch(a, b)
    return math.abs((a[1] or 0) - (b[1] or 0)) <= 2
    and math.abs((a[2] or 0) - (b[2] or 0)) <= 2
    and math.abs((a[3] or 0) - (b[3] or 0)) <= 2
end
 
local function refreshTitleEditorUI()
    for id, btn in pairs(fontButtons) do
        btn.BackgroundColor3 = (id == selectedFont) and AKSEN or ABU
    end
    for idx, w in ipairs(WARNA_PRESET) do
        local st = colorStrokes[idx]
        if st then
            st.Transparency = colorsMatch(w.rgb, selectedColor) and 0 or 0.85
            st.Thickness = colorsMatch(w.rgb, selectedColor) and 2.5 or 1
        end
    end
    inputTitle.Font = FONT_MAP[selectedFont] or Enum.Font.GothamBlack
    inputTitle.TextColor3 = Color3.fromRGB(selectedColor[1] or 255, selectedColor[2] or 225, selectedColor[3] or 140)
end
 
for idx, f in ipairs(FONTS) do
    local b = Instance.new("TextButton")
    b.LayoutOrder = 10 + idx
    b.Size = UDim2.new(1, -6, 0, 30)
    b.BackgroundColor3 = ABU
    b.TextColor3 = Color3.new(1, 1, 1)
    b.Font = f.enum
    b.TextSize = 14
    b.Text = f.nama
    b.Parent = editorScroll
    corner(b, 6)
    fontButtons[f.id] = b
    b.Activated:Connect(function()
        selectedFont = f.id
        refreshTitleEditorUI()
    end)
end
 
local colorLabel = Instance.new("TextLabel")
colorLabel.LayoutOrder = 30
colorLabel.Size = UDim2.new(1, -6, 0, 20)
colorLabel.BackgroundTransparency = 1
colorLabel.Text = "Pilih Warna Title:"
colorLabel.TextColor3 = Color3.fromRGB(165, 180, 205)
colorLabel.Font = Enum.Font.GothamBold
colorLabel.TextSize = 11
colorLabel.TextXAlignment = Enum.TextXAlignment.Left
colorLabel.Parent = editorScroll
 
local colorGrid = Instance.new("Frame")
colorGrid.LayoutOrder = 31
colorGrid.Size = UDim2.new(1, -6, 0, 74)
colorGrid.BackgroundTransparency = 1
colorGrid.Parent = editorScroll
local cgLayout = Instance.new("UIGridLayout")
cgLayout.CellSize = UDim2.new(0.235, 0, 0, 32)
cgLayout.CellPadding = UDim2.new(0.02, 0, 0, 6)
cgLayout.Parent = colorGrid
 
for idx, w in ipairs(WARNA_PRESET) do
    local cb = Instance.new("TextButton")
    cb.BackgroundColor3 = Color3.fromRGB(w.rgb[1], w.rgb[2], w.rgb[3])
    cb.Text = w.nama
    cb.TextColor3 = Color3.fromRGB(15, 15, 20)
    cb.Font = Enum.Font.GothamBold
    cb.TextSize = 10
    cb.TextWrapped = true
    cb.Parent = colorGrid
    corner(cb, 6)
    local st = Instance.new("UIStroke")
    st.Color = Color3.new(1, 1, 1)
    st.Transparency = 0.85
    st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    st.Parent = cb
    colorStrokes[idx] = st
    cb.Activated:Connect(function()
        selectedColor = {w.rgb[1], w.rgb[2], w.rgb[3]}
        refreshTitleEditorUI()
    end)
end
 
local btnSaveTitle = Instance.new("TextButton")
btnSaveTitle.Position = UDim2.new(0, 12, 1, -44)
btnSaveTitle.Size = UDim2.new(1, -24, 0, 36)
btnSaveTitle.BackgroundColor3 = AKSEN
btnSaveTitle.TextColor3 = Color3.new(1, 1, 1)
btnSaveTitle.Font = Enum.Font.GothamBlack
btnSaveTitle.TextSize = 14
btnSaveTitle.Text = "Simpan Title Custom"
btnSaveTitle.Parent = panelTitle
corner(btnSaveTitle, 8)
 
btnSaveTitle.Activated:Connect(function()
    saveCustomTitle:FireServer(inputTitle.Text, selectedFont, selectedColor)
    showToast(true, "Menyimpan title '" .. inputTitle.Text .. "'...")
end)
 
-- ===== PANEL ADMIN LENGKAP (WARNA TOMBOL NETRAL KECUALI STATUS AKTIF!) =====
local panelAdmin = Instance.new("Frame")
panelAdmin.AnchorPoint = Vector2.new(1, 0)
panelAdmin.Position = UDim2.new(1, -10, 0, 6)
panelAdmin.Size = UDim2.new(0, 376, 0.82, 0)
panelAdmin.BackgroundColor3 = GELAP
panelAdmin.BackgroundTransparency = 0.05
panelAdmin.Visible = false
panelAdmin.Active = true
panelAdmin.Parent = gui
corner(panelAdmin, 12)
local adminSizeLimit = Instance.new("UISizeConstraint")
adminSizeLimit.MaxSize = Vector2.new(390, 500)
adminSizeLimit.MinSize = Vector2.new(260, 180)
adminSizeLimit.Parent = panelAdmin
 
local adminHdr = Instance.new("TextLabel")
adminHdr.Position = UDim2.new(0, 12, 0, 6)
adminHdr.Size = UDim2.new(1, -50, 0, 28)
adminHdr.BackgroundTransparency = 1
adminHdr.Text = "🛡️ Panel Tools Admin (Permanen)"
adminHdr.TextColor3 = Color3.fromRGB(255, 225, 140)
adminHdr.Font = Enum.Font.GothamBlack
adminHdr.TextSize = 15
adminHdr.TextXAlignment = Enum.TextXAlignment.Left
adminHdr.Parent = panelAdmin
 
local btnCloseAdmin = Instance.new("TextButton")
btnCloseAdmin.AnchorPoint = Vector2.new(1, 0)
btnCloseAdmin.Position = UDim2.new(1, -8, 0, 6)
btnCloseAdmin.Size = UDim2.new(0, 28, 0, 28)
btnCloseAdmin.BackgroundColor3 = ABU
btnCloseAdmin.Text = "✕"
btnCloseAdmin.TextColor3 = Color3.new(1, 1, 1)
btnCloseAdmin.Font = Enum.Font.GothamBold
btnCloseAdmin.TextSize = 13
btnCloseAdmin.Parent = panelAdmin
corner(btnCloseAdmin, 6)
btnCloseAdmin.Activated:Connect(function()
    local bukaMenu = player:FindFirstChild("BukaMenu")
    if bukaMenu then
        bukaMenu.Value = ""
    end
end)
 
local adminScroll = Instance.new("ScrollingFrame")
adminScroll.Position = UDim2.new(0, 10, 0, 40)
adminScroll.Size = UDim2.new(1, -20, 1, -50)
adminScroll.BackgroundTransparency = 1
adminScroll.ScrollBarThickness = 5
adminScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
adminScroll.CanvasSize = UDim2.new()
adminScroll.Parent = panelAdmin
local adminList = Instance.new("UIListLayout")
adminList.Padding = UDim.new(0, 6)
adminList.SortOrder = Enum.SortOrder.LayoutOrder
adminList.Parent = adminScroll
 
local selectedTargetId = player.UserId
 
local function clearChildren(parent)
    for _, c in ipairs(parent:GetChildren()) do
        if c:IsA("GuiObject") then
            c:Destroy()
        end
    end
end
 
local function makeAdminBtn(text, color, order, cb, textColor)
    local b = Instance.new("TextButton")
    b.LayoutOrder = order
    b.Size = UDim2.new(1, -6, 0, 32)
    b.BackgroundColor3 = color or ABU
    b.TextColor3 = textColor or Color3.new(1, 1, 1)
    b.Font = Enum.Font.GothamBold
    b.TextSize = 13
    b.Text = text
    b.Parent = adminScroll
    corner(b, 6)
    b.Activated:Connect(cb)
    return b
end
 
local function makeSectionLabel(text, order)
    local l = Instance.new("TextLabel")
    l.LayoutOrder = order
    l.Size = UDim2.new(1, -6, 0, 22)
    l.BackgroundTransparency = 1
    l.Text = text
    l.TextColor3 = Color3.fromRGB(165, 180, 205)
    l.Font = Enum.Font.GothamBold
    l.TextSize = 12
    l.TextXAlignment = Enum.TextXAlignment.Left
    l.Parent = adminScroll
    return l
end
 
local function makeRowContainer(order, height)
    local f = Instance.new("Frame")
    f.LayoutOrder = order
    f.Size = UDim2.new(1, -6, 0, height or 34)
    f.BackgroundTransparency = 1
    f.Parent = adminScroll
    local g = Instance.new("UIGridLayout")
    g.CellSize = UDim2.new(0.49, 0, 1, 0)
    g.CellPadding = UDim2.new(0.02, 0, 0, 4)
    g.Parent = f
    return f
end
 
local function makeGridBtn(parent, text, color, cb, textColor)
    local b = Instance.new("TextButton")
    b.BackgroundColor3 = color or ABU
    b.TextColor3 = textColor or Color3.new(1, 1, 1)
    b.Font = Enum.Font.GothamBold
    b.TextSize = 12
    b.Text = text
    b.Parent = parent
    corner(b, 6)
    b.Activated:Connect(cb)
    return b
end
 
local function loadThumbAsync(imgLabel, uid)
    task.spawn(function()
        local ok, content = pcall(function()
            return Players:GetUserThumbnailAsync(uid, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
        end)
        if ok and content and imgLabel.Parent then
            imgLabel.Image = content
        end
    end)
end
 
local rebuildAdminPanel
 
local function fireAndRefresh(action, payload)
    adminAction:FireServer(action, payload)
    task.delay(0.28, function()
        if panelAdmin.Visible and rebuildAdminPanel then
            rebuildAdminPanel()
        end
    end)
end
 
rebuildAdminPanel = function()
    clearChildren(adminScroll)
    makeAdminBtn("🔄 Muat Ulang Daftar Pemain", ABU, 1, rebuildAdminPanel)

    -- Pengaturan Luck Fishing berada langsung di Panel Admin, bukan tombol/panel terpisah.
    makeSectionLabel("🎣 LUCK FISHING GLOBAL — Semua Server", 2)
    local luckStatusText = "Status Luck: memuat..."
    local luckStatusLabel = Instance.new("TextLabel")
    luckStatusLabel.LayoutOrder = 3
    luckStatusLabel.Size = UDim2.new(1, -6, 0, 34)
    luckStatusLabel.BackgroundColor3 = Color3.fromRGB(26, 30, 38)
    luckStatusLabel.TextColor3 = Color3.fromRGB(255, 225, 140)
    luckStatusLabel.Font = Enum.Font.GothamBold
    luckStatusLabel.TextSize = 12
    luckStatusLabel.TextWrapped = true
    luckStatusLabel.Text = luckStatusText
    luckStatusLabel.Parent = adminScroll
    corner(luckStatusLabel, 6)

    local luckMultiplierBox = Instance.new("TextBox")
    luckMultiplierBox.LayoutOrder = 4
    luckMultiplierBox.Size = UDim2.new(1, -6, 0, 32)
    luckMultiplierBox.BackgroundColor3 = Color3.fromRGB(26, 30, 38)
    luckMultiplierBox.TextColor3 = Color3.new(1, 1, 1)
    luckMultiplierBox.Font = Enum.Font.Gotham
    luckMultiplierBox.TextSize = 13
    luckMultiplierBox.PlaceholderText = "Multiplier Luck (1-100, contoh 100)"
    luckMultiplierBox.Text = "100"
    luckMultiplierBox.ClearTextOnFocus = false
    luckMultiplierBox.Parent = adminScroll
    corner(luckMultiplierBox, 6)

    local luckMinutesBox = Instance.new("TextBox")
    luckMinutesBox.LayoutOrder = 5
    luckMinutesBox.Size = UDim2.new(1, -6, 0, 32)
    luckMinutesBox.BackgroundColor3 = Color3.fromRGB(26, 30, 38)
    luckMinutesBox.TextColor3 = Color3.new(1, 1, 1)
    luckMinutesBox.Font = Enum.Font.Gotham
    luckMinutesBox.TextSize = 13
    luckMinutesBox.PlaceholderText = "Durasi menit (1-180, contoh 30)"
    luckMinutesBox.Text = "30"
    luckMinutesBox.ClearTextOnFocus = false
    luckMinutesBox.Parent = adminScroll
    corner(luckMinutesBox, 6)

    local function invokeLuck(action, payload)
        if not luckRemote then
            luckStatusLabel.Text = "Luck Fishing belum siap. Pastikan Script_luckFishing berjalan di ServerScriptService."
            return
        end
        task.spawn(function()
            local callOk, result = pcall(function()
                return luckRemote:InvokeServer(action, payload or {})
            end)
            if not luckStatusLabel.Parent then return end
            if not callOk or type(result) ~= "table" then
                luckStatusLabel.Text = "Gagal menghubungi sistem Luck Fishing. Periksa Output server."
                return
            end
            local st = result.status or result
            if result.message then
                luckStatusLabel.Text = result.message
            end
            if st.active then
                local mins = math.ceil((tonumber(st.remaining) or 0) / 60)
                luckStatusLabel.Text = (result.message and (result.message .. "\n") or "") .. "🟢 AKTIF x" .. tostring(st.multiplier) .. " • sisa " .. tostring(mins) .. " menit"
            elseif not result.message then
                luckStatusLabel.Text = "🔴 Luck Fishing NONAKTIF"
            end
        end)
    end

    local luckButtons = makeRowContainer(6, 34)
    makeGridBtn(luckButtons, "⚡ AKTIFKAN GLOBAL", Color3.fromRGB(34, 125, 82), function()
        local multiplier = tonumber(luckMultiplierBox.Text)
        local minutes = tonumber(luckMinutesBox.Text)
        if not multiplier or not minutes then
            luckStatusLabel.Text = "Masukkan angka multiplier dan durasi terlebih dahulu."
            return
        end
        invokeLuck("set", {multiplier = multiplier, minutes = minutes})
    end)
    makeGridBtn(luckButtons, "⛔ MATIKAN LUCK", Color3.fromRGB(145, 55, 55), function()
        invokeLuck("off", {})
    end)

    local luckRefreshRow = makeRowContainer(7, 30)
    makeGridBtn(luckRefreshRow, "↻ Cek Status Luck", ABU, function()
        invokeLuck("status", {})
    end)
    makeGridBtn(luckRefreshRow, "Atur Default x100 / 30m", ABU, function()
        luckMultiplierBox.Text = "100"
        luckMinutesBox.Text = "30"
    end)
    invokeLuck("status", {})

    local ok, daftar = pcall(function()
        return adminFetchPlayers:InvokeServer()
    end)
    if not ok or type(daftar) ~= "table" then
        makeSectionLabel("Gagal memuat daftar pemain.", 2)
        return
    end
    
    makeSectionLabel("1. Pilih Target Pemain:", 10)
    local selInfo = nil
    for _, pInfo in ipairs(daftar) do
        if pInfo.userId == selectedTargetId then
            selInfo = pInfo
            break
        end
    end
    if not selInfo and #daftar > 0 then
        selInfo = daftar[1]
        selectedTargetId = selInfo.userId
    end
    local targetDisplay = selInfo and selInfo.displayName or player.DisplayName
    
    for i, pInfo in ipairs(daftar) do
        local isSel = (pInfo.userId == selectedTargetId)
        local roleTag = pInfo.adminRank >= 2 and " [OWNER]" or (pInfo.adminRank == 1 and " [ADMIN]" or "")
        local rowBtn = Instance.new("TextButton")
        rowBtn.LayoutOrder = 10 + i
        rowBtn.Size = UDim2.new(1, -6, 0, 38)
        rowBtn.BackgroundColor3 = isSel and AKSEN or ABU
        rowBtn.Text = ""
        rowBtn.Parent = adminScroll
        corner(rowBtn, 6)
        
        local av = Instance.new("ImageLabel")
        av.Position = UDim2.new(0, 6, 0.5, -14)
        av.Size = UDim2.new(0, 28, 0, 28)
        av.BackgroundColor3 = GELAP
        av.BorderSizePixel = 0
        av.Parent = rowBtn
        corner(av, 999)
        loadThumbAsync(av, pInfo.userId)
        
        local lbl = Instance.new("TextLabel")
        lbl.Position = UDim2.new(0, 42, 0, 0)
        lbl.Size = UDim2.new(1, -48, 1, 0)
        lbl.BackgroundTransparency = 1
        lbl.TextColor3 = Color3.new(1, 1, 1)
        lbl.Font = Enum.Font.GothamBold
        lbl.TextSize = 12
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.TextTruncate = Enum.TextTruncate.AtEnd
        lbl.Text = (isSel and "▶ " or "") .. pInfo.displayName .. roleTag
        lbl.Parent = rowBtn
        
        rowBtn.Activated:Connect(function()
            selectedTargetId = pInfo.userId
            rebuildAdminPanel()
        end)
    end
    
    -- Peta status aktif milik target agar warna tombol HANYA menyala kalau status sedang aktif!
    local selOwned = {}
    if selInfo and type(selInfo.items) == "table" then
        for _, n in ipairs(selInfo.items) do
            selOwned[n] = true
        end
    end
    local selSubs = {}
    if selInfo and type(selInfo.subTitles) == "table" then
        for _, s in ipairs(selInfo.subTitles) do
            selSubs[s] = true
        end
    elseif selInfo and type(selInfo.subTitle) == "string" and selInfo.subTitle ~= "" then
        for part in string.gmatch(selInfo.subTitle, "[^|]+") do
            local tr = part:match("^%s*(.-)%s*$")
            if tr and tr ~= "" then
                selSubs[tr] = true
            end
        end
    end
    
    local isFrozen = selInfo and selInfo.isFrozen == true
    local isInvisible = selInfo and selInfo.isInvisible == true
    local isGod = selInfo and selInfo.isGod == true
    local isFast = selInfo and (selInfo.walkSpeed or 16) >= 40
    local canTitle = selInfo and selInfo.canCustomTitle == true
    local lockVal = ReplicatedStorage:FindFirstChild("ServerTerkunci")
    local isLocked = lockVal and lockVal.Value == true
    
    makeSectionLabel("2. Aksi Karakter ke Target (" .. targetDisplay .. "):", 100)
    local r1 = makeRowContainer(101, 32)
    makeGridBtn(r1, "TP Ke Target", ABU, function() adminAction:FireServer("TPTo", {targetUserId = selectedTargetId}) end)
        makeGridBtn(r1, "Bring Ke Sini", ABU, function() adminAction:FireServer("Bring", {targetUserId = selectedTargetId}) end)
            
            local r2 = makeRowContainer(102, 32)
            makeGridBtn(r2, isFrozen and "✓ Sedang Beku" or "Bekukan", isFrozen and AKTIF_BIRU or ABU, function()
                fireAndRefresh("Freeze", {targetUserId = selectedTargetId, value = true})
            end)
            makeGridBtn(r2, "Cairkan", ABU, function()
                fireAndRefresh("Freeze", {targetUserId = selectedTargetId, value = false})
            end)
            
            local r3 = makeRowContainer(103, 32)
            makeGridBtn(r3, isFast and "✓ Speed Cepat (48)" or "Speed Cepat (48)", isFast and AKTIF_HIJAU or ABU, function()
                fireAndRefresh("Speed", {targetUserId = selectedTargetId, value = 48})
            end)
            makeGridBtn(r3, "Speed Normal (16)", ABU, function()
                fireAndRefresh("Speed", {targetUserId = selectedTargetId, value = 16})
            end)
            
            local r4 = makeRowContainer(104, 32)
            makeGridBtn(r4, isInvisible and "✓ Mode Hantu AKTIF" or "Toggle Hantu", isInvisible and AKTIF_UNGU or ABU, function()
                fireAndRefresh("Invisible", {targetUserId = selectedTargetId})
            end)
            makeGridBtn(r4, isGod and "✓ God Mode AKTIF" or "Toggle God Mode", isGod and AKTIF_EMAS or ABU, function()
                fireAndRefresh("GodMode", {targetUserId = selectedTargetId})
            end)
            
            local r5 = makeRowContainer(105, 32)
            makeGridBtn(r5, "Heal Penuh", ABU, function() adminAction:FireServer("Heal", {targetUserId = selectedTargetId}) end)
                makeGridBtn(r5, "Respawn Target", ABU, function() adminAction:FireServer("Respawn", {targetUserId = selectedTargetId}) end)
                    
                    makeSectionLabel("3. Item Jahil Spesial (Anti-Duplikat):", 120)
                    makeAdminBtn("🎒 Ambil Semua Item Spesial ke Tas Saya", ABU, 121, function()
                        fireAndRefresh("AdminEquipAllItems", {})
                    end)
                    for idx, itemName in ipairs(SPECIAL_ITEMS) do
                        local owned = selOwned[itemName] == true
                        local row = makeRowContainer(121 + idx, 30)
                        makeGridBtn(row, owned and ("✓ Dimiliki: " .. itemName) or ("+ Beri " .. itemName), owned and AKTIF_HIJAU or ABU, function()
                            fireAndRefresh("GrantItem", {targetUserId = selectedTargetId, itemName = itemName})
                        end)
                        makeGridBtn(row, "- Tarik " .. itemName, ABU, function()
                            fireAndRefresh("RevokeItem", {targetUserId = selectedTargetId, itemName = itemName})
                        end, Color3.fromRGB(252, 165, 165))
                    end
                    
                    makeSectionLabel("4. Hak Custom Title & Sub-Title Bertumpuk (|):", 140)
                    local rt1 = makeRowContainer(141, 32)
                    makeGridBtn(rt1, canTitle and "✓ Custom Title Diizinkan" or "Izinkan Custom Title", canTitle and AKTIF_HIJAU or ABU, function()
                        fireAndRefresh("GrantCustomTitlePerm", {targetUserId = selectedTargetId, value = true})
                    end)
                    makeGridBtn(rt1, "Cabut Custom Title", ABU, function()
                        fireAndRefresh("GrantCustomTitlePerm", {targetUserId = selectedTargetId, value = false})
                    end, Color3.fromRGB(252, 165, 165))
                    
                    for idx, sub in ipairs(SUBTITLES) do
                        local hasSub = selSubs[sub] == true
                        local label = hasSub and ("✓ Terpasang: " .. sub .. " (Ketuk Lepas)") or ("+ Tambah Sub-Title: " .. sub)
                        makeAdminBtn(label, hasSub and AKTIF_BIRU or ABU, 141 + idx, function()
                            fireAndRefresh("ToggleSubTitle", {targetUserId = selectedTargetId, subTitle = sub})
                        end)
                    end
                    
                    local customSubBox = Instance.new("TextBox")
                    customSubBox.LayoutOrder = 152
                    customSubBox.Size = UDim2.new(1, -6, 0, 30)
                    customSubBox.BackgroundColor3 = Color3.fromRGB(26, 30, 38)
                    customSubBox.TextColor3 = Color3.new(1, 1, 1)
                    customSubBox.Font = Enum.Font.Gotham
                    customSubBox.TextSize = 12
                    customSubBox.PlaceholderText = "Atau tulis Sub-Title lain (mis. Co-Owner)..."
                    customSubBox.Text = ""
                    customSubBox.Parent = adminScroll
                    corner(customSubBox, 6)
                    
                    local rSubAct = makeRowContainer(153, 30)
                    makeGridBtn(rSubAct, "+ Tambah Sub-Title Kustom", ABU, function()
                        if customSubBox.Text ~= "" then
                            fireAndRefresh("ToggleSubTitle", {targetUserId = selectedTargetId, subTitle = customSubBox.Text})
                            customSubBox.Text = ""
                        end
                    end)
                    makeGridBtn(rSubAct, "Hapus Semua Sub-Title", ABU, function()
                        fireAndRefresh("ClearSubTitles", {targetUserId = selectedTargetId})
                    end, Color3.fromRGB(252, 165, 165))
                    
                    makeSectionLabel("5. Uang Jepang (Sen/Yen) ke Target / Diri Sendiri:", 160)
                    local rc1 = makeRowContainer(161, 32)
                    makeGridBtn(rc1, "+¥10 (1.000 Sen)", ABU, function()
                        fireAndRefresh("AddCoins", {targetUserId = selectedTargetId, amount = 1000})
                    end)
                    makeGridBtn(rc1, "+¥100 (10.000 Sen)", ABU, function()
                        fireAndRefresh("AddCoins", {targetUserId = selectedTargetId, amount = 10000})
                    end)
                    local rc2 = makeRowContainer(162, 32)
                    makeGridBtn(rc2, "+¥10.000 (1jt Sen)", ABU, function()
                        fireAndRefresh("AddCoins", {targetUserId = selectedTargetId, amount = 1000000})
                    end)
                    makeGridBtn(rc2, "-100 Sen", ABU, function()
                        fireAndRefresh("AddCoins", {targetUserId = selectedTargetId, amount = -100})
                    end, Color3.fromRGB(252, 165, 165))
                    
                    makeSectionLabel("6. Moderasi Peta & Pengumuman:", 180)
                    local annBox = Instance.new("TextBox")
                    annBox.LayoutOrder = 181
                    annBox.Size = UDim2.new(1, -6, 0, 32)
                    annBox.BackgroundColor3 = Color3.fromRGB(26, 30, 38)
                    annBox.TextColor3 = Color3.new(1, 1, 1)
                    annBox.Font = Enum.Font.Gotham
                    annBox.TextSize = 13
                    annBox.PlaceholderText = "Tulis pengumuman seluruh server..."
                    annBox.Text = ""
                    annBox.Parent = adminScroll
                    corner(annBox, 6)
                    
                    makeAdminBtn("📢 Kirim Pengumuman Global", ABU, 182, function()
                        adminAction:FireServer("Announce", {message = annBox.Text})
                        annBox.Text = ""
                    end)
                    
                    local rm = makeRowContainer(183, 32)
                    makeGridBtn(rm, "🚤 Reset Perahu", ABU, function() adminAction:FireServer("ResetBoats", {}) end)
                        makeGridBtn(rm, isLocked and "🔒 Server DIKUNCI" or "🔓 Kunci/Buka Server", isLocked and AKTIF_EMAS or ABU, function()
                            fireAndRefresh("LockServer", {})
                        end)
                        
                        local rk = makeRowContainer(184, 32)
                        makeGridBtn(rk, "Kick Target", ABU, function()
                            adminAction:FireServer("Kick", {targetUserId = selectedTargetId, reason = "Dikeluarkan oleh Admin."})
                        end, Color3.fromRGB(252, 165, 165))
                        makeGridBtn(rk, "Ban Permanen Target", ABU, function()
                            adminAction:FireServer("Ban", {targetUserId = selectedTargetId, reason = "Melanggar aturan peta."})
                        end, Color3.fromRGB(248, 113, 113))
                        
                        if tonumber(player:GetAttribute("AdminRank") or 0) >= 2 then
                            local isTargetAdmin = selInfo and selInfo.adminRank == 1
                            local ro = makeRowContainer(185, 32)
                            makeGridBtn(ro, isTargetAdmin and "✓ Sudah ADMIN" or "Angkat Admin", isTargetAdmin and AKTIF_HIJAU or ABU, function()
                                fireAndRefresh("SetAdminRank", {targetUserId = selectedTargetId, rank = 1})
                            end)
                            makeGridBtn(ro, "Cabut Admin", ABU, function()
                                fireAndRefresh("SetAdminRank", {targetUserId = selectedTargetId, rank = 0})
                            end, Color3.fromRGB(252, 165, 165))
                        end
                    end
                    
                    task.spawn(function()
                        local bukaMenu = player:WaitForChild("BukaMenu", 15)
                        if not bukaMenu then
                            return
                        end
                        bukaMenu.Changed:Connect(function(val)
                            panelAdmin.Visible = (val == "admin")
                            panelTitle.Visible = (val == "title")
                            if val == "admin" then
                                rebuildAdminPanel()
                            elseif val == "title" then
                                inputTitle.Text = tostring(player:GetAttribute("CustomTitle") or "")
                                selectedFont = tostring(player:GetAttribute("CustomTitleFont") or "GothamBlack")
                                local cAttr = player:GetAttribute("CustomTitleColor")
                                if typeof(cAttr) == "Color3" then
                                    selectedColor = {
                                    math.round(cAttr.R * 255),
                                    math.round(cAttr.G * 255),
                                    math.round(cAttr.B * 255),
                                    }
                                end
                                refreshTitleEditorUI()
                            end
                        end)
                    end)

