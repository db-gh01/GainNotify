-- Two panes, dark panels, lavender accent and drawn switches, following vana/draw.lua.
local M = {opened={false}}
local imgui = vana.imgui
local cfg = require('gn_config')
local pages = require('gn_ui_pages')
local wrap = require('gn_wrap')
local select = require('gn_select').new(imgui)
-- VanaCore's native ImGui does not expose Ashita's global enum constants.
-- These are ImGui 1.92 values, as documented in vana/draw.lua.
local COL = {Text=0,WindowBg=2,ChildBg=3,PopupBg=4,Border=5,FrameBg=7,
    FrameBgHovered=8,FrameBgActive=9,TitleBg=10,TitleBgActive=11,
    CheckMark=18,SliderGrab=19,SliderGrabActive=20,Button=21,ButtonHovered=22,
    ButtonActive=23,Header=24,HeaderHovered=25,HeaderActive=26,Separator=27}
local VAR = {WindowPadding=2,WindowRounding=3,FramePadding=11,FrameRounding=12,ItemSpacing=14}
local font, page, inputs = nil, 1, {}
local help_layouts={}
local scale = 1
local pending_size
local reset_scroll=false
function M.reset_inputs() inputs={} end
local P = {bg=0xFF231C1C,side=0xFF1B1616,text=0xFFF3EFEF,dim=0xFFB7ADAD,
    accent=0xFFFFC5BA,active=0xFF453535,off=0xFF5A4949,line=0xFF594646,
    help_bg=0xFF2B2222,help_text=0xFFDED5D5}
local function rgba(c)
    return {c%256/255,math.floor(c/256)%256/255,math.floor(c/65536)%256/255,math.floor(c/16777216)/255}
end
local function S(v) return v*scale end
local function tr(c,jp,en) return c.language == 'JP' and jp or en end
function M.initialize()
    local path = (os.getenv('WINDIR') or 'C:\\Windows') .. '\\Fonts\\YuGothB.ttc'
    font = imgui.AddFontFromFileTTF(path,20)
    if not font then print('[gainnotify] Cannot load ' .. path) end
end
local function hit(id,x,y,w,h)
    imgui.SetCursorScreenPos({x,y})
    return imgui.InvisibleButton(id,{w,h}),imgui.IsItemHovered(),imgui.IsItemActive()
end
local function rect(dl,x,y,w,h,color,r)
    dl:AddRectFilled({x,y},{x+w,y+h},color,r or 0)
end
local function format_help(c,key,text)
    local x,y=imgui.GetCursorScreenPos()
    local width=imgui.GetContentRegionAvail()
    local padding,gap=S(12),S(6)
    local title=tr(c,'書式の説明','Format help')
    local layout=help_layouts[key]
    if not layout or layout.text~=text or layout.width~=width or layout.scale~=scale then
        local wrapped=wrap.wrap(text,math.max(1,width-2*padding),function(s)return imgui.CalcTextSize(s)end)
        local _,body_height=imgui.CalcTextSize(wrapped)
        local _,title_height=imgui.CalcTextSize(title)
        layout={text=text,width=width,scale=scale,wrapped=wrapped,
            body_height=body_height,title_height=title_height}
        help_layouts[key]=layout
    end
    local height=2*padding+layout.title_height+gap+layout.body_height
    local dl=imgui.GetWindowDrawList()
    rect(dl,x,y,width,height,P.help_bg,S(6))
    dl:AddRect({x,y},{x+width,y+height},P.line,S(6),0,S(1))
    imgui.SetCursorScreenPos({x+padding,y+padding})
    imgui.PushStyleColor(COL.Text,rgba(P.accent));imgui.Text(title);imgui.PopStyleColor()
    imgui.SetCursorScreenPos({x+padding,y+padding+layout.title_height+gap})
    imgui.PushStyleColor(COL.Text,rgba(P.help_text))
    imgui.Text((layout.wrapped:gsub('%%','%%%%')))
    imgui.PopStyleColor()
    imgui.SetCursorScreenPos({x,y+height+S(12)})
    imgui.Dummy({width,0})
end
local function toggle(c,key,id,dl,x,y,changed)
    if hit(id,x,y,S(46),S(26)) then c[key]=not c[key];changed() end
    rect(dl,x,y,S(46),S(26),c[key] and P.accent or P.off,S(13))
    dl:AddCircleFilled({x+S(c[key] and 33 or 13),y+S(13)},S(10),P.text,24)
end
local function draw_row(c,row,changed)
    if row.when and not row.when(c) then return end
    local kind,key,jp,en,format = unpack(row)
    if kind=='section' then
        imgui.Spacing();imgui.Text(tr(c,jp,en));imgui.Separator();imgui.Spacing()
        return
    end
    if kind=='format' then
        imgui.Text(tr(c,jp,en))
        local input=inputs[key]
        if not input or input.source~=c[key] then
            input={source=c[key],value={c[key]}};inputs[key]=input
        end
        local width=imgui.GetContentRegionAvail()
        imgui.SetNextItemWidth(math.max(S(80),width-S(80)))
        imgui.InputText('##gn_'..key,input.value,4097)
        imgui.SameLine()
        if imgui.Button(tr(c,'適用','Apply')..'##gn_apply_'..key,{S(68),0}) then
            c[key]=input.value[1];cfg.normalize(c)
            input.source=c[key];input.value={c[key]};changed()
        end
        format_help(c,key,tr(c,row.help[1],row.help[2]))
        imgui.Spacing()
        return
    end
    local x,y = imgui.GetCursorScreenPos()
    local width = imgui.GetContentRegionAvail()
    local right,cw = x+width-S(4),S(255)
    imgui.PushTextWrapPos(imgui.GetCursorPosX()+width-cw-S(14))
    imgui.TextWrapped(tr(c,jp,en)); imgui.PopTextWrapPos()
    local _,end_y = imgui.GetCursorScreenPos()
    local id,dl = '##gn_'..key,imgui.GetWindowDrawList()
    if kind == 'toggle' then
        toggle(c,key,id,dl,right-S(46),y,changed)
    elseif kind == 'number' then
        local lo,hi = unpack(cfg.ranges[key])
        local bx,tw = right-cw,cw-S(94)
        local _,_,active = hit(id,bx,y,tw,S(30))
        if active then
            local mx = imgui.GetMousePos()
            local factor = format == '%.0f' and 1 or (format == '%.1f' and 10 or 100)
            c[key] = math.floor((lo+math.max(0,math.min(1,(mx-bx)/tw))*(hi-lo))*factor+.5)/factor
            changed()
        end
        local t = (c[key]-lo)/(hi-lo)
        rect(dl,bx,y+S(13),tw,S(4),P.off,S(2))
        if t > 0 then rect(dl,bx,y+S(13),tw*t,S(4),P.accent,S(2)) end
        dl:AddCircleFilled({bx+tw*t,y+S(15)},S(7),P.text,24)
        imgui.SetCursorScreenPos({right-S(82),y}); imgui.SetNextItemWidth(S(82))
        local number = {c[key]}
        if imgui.InputFloat(id..'_value',number,0,0,format) then c[key]=number[1];cfg.normalize(c);changed() end
    elseif kind == 'color' then
        imgui.SetCursorScreenPos({right-S(100),y});imgui.SetNextItemWidth(S(100))
        if imgui.ColorEdit4(id,c[key],32+65536) then changed() end
    elseif kind == 'choice' then
        local options={}
        for _,option in ipairs(row.options) do
            options[#options+1]={option[1],tr(c,option[2],option[3])}
        end
        imgui.SetCursorScreenPos({right-cw,y})
        select.button(id,c[key],options,cw,function(value) c[key]=value;changed() end,scale)
    elseif kind == 'font' then
        local input=inputs[key]
        if not input or input.source~=c[key] then
            input={source=c[key],value={c[key]}};inputs[key]=input
        end
        imgui.SetCursorScreenPos({right-cw,y});imgui.SetNextItemWidth(cw-S(65))
        imgui.InputText(id,input.value,128);imgui.SameLine()
        if imgui.Button(tr(c,'適用','Apply')..'##gn_apply_'..key,{S(57),0}) then
            c[key]=input.value[1];cfg.normalize(c)
            input.source=c[key];input.value={c[key]};changed()
        end
    end
    imgui.SetCursorScreenPos({x,math.max(y+S(45),end_y+S(8))})
    imgui.Dummy({width,S(1)})
end
function M.draw(c,changed,test,clear,status,test_gil)
    if not M.opened[1] then select.close();return end
    select.begin_frame()
    scale = c.ui_scale/100
    if font then
        if font.LegacySize then imgui.PushFont(font,20*scale) else imgui.PushFont(font) end
    end
    local colors = {
        {COL.WindowBg,P.bg},{COL.ChildBg,P.side},{COL.Text,P.text},
        {COL.FrameBg,P.side},{COL.Button,P.off},{COL.ButtonHovered,P.active},
        {COL.Header,P.active},{COL.HeaderHovered,P.off},{COL.TitleBgActive,P.side},
        {COL.PopupBg,P.bg},{COL.Border,P.line},{COL.TitleBg,P.side},
        {COL.FrameBgHovered,P.active},{COL.FrameBgActive,P.off},{COL.ButtonActive,P.active},
        {COL.CheckMark,P.accent},{COL.SliderGrab,P.accent},{COL.SliderGrabActive,P.text},
        {COL.HeaderActive,P.active},{COL.Separator,P.line},
    }
    for _,v in ipairs(colors) do imgui.PushStyleColor(v[1],rgba(v[2])) end
    imgui.PushStyleVar(VAR.WindowPadding,{S(18),S(16)})
    imgui.PushStyleVar(VAR.ItemSpacing,{S(10),S(10)})
    imgui.PushStyleVar(VAR.FramePadding,{S(8),S(5)})
    imgui.PushStyleVar(VAR.WindowRounding,S(10))
    imgui.PushStyleVar(VAR.FrameRounding,S(5))
    imgui.SetNextWindowSize({S(940),S(820)},4)
    if pending_size then imgui.SetNextWindowSize(pending_size,1);pending_size=nil end
    imgui.SetNextWindowSizeConstraints({S(840),S(480)},{S(1600),S(1400)})
    if imgui.Begin('GainNotify - '..tr(c,'設定','Settings')..'###gainnotify_settings',M.opened) then
        if not font or not font.LegacySize then imgui.SetWindowFontScale(scale) end
        imgui.AlignTextToFramePadding()
        imgui.Text(tr(c,'表示言語','Language'));imgui.SameLine()
        select.button('gn_language',c.language,{{'JP','日本語'},{'EN','English'}},S(110),
            function(value) c.language=value;changed() end,scale)
        imgui.SameLine();imgui.AlignTextToFramePadding()
        imgui.Text(tr(c,'画面倍率','UI scale'));imgui.SameLine()
        local scales={};for n=75,200,25 do scales[#scales+1]={n,('%d%%'):format(n)} end
        local window_w,window_h=imgui.GetWindowSize()
        select.button('gn_scale',c.ui_scale,scales,S(105),function(value)
            local ratio=value/c.ui_scale
            pending_size={window_w*ratio,window_h*ratio};c.ui_scale=value;changed()
        end,scale)
        imgui.Separator()
        local _,height = imgui.GetContentRegionAvail()
        if imgui.BeginChild('##gn_nav',{S(205),height},false) then
            for i,p in ipairs(pages) do
                local x,y = imgui.GetCursorScreenPos()
                local w = imgui.GetContentRegionAvail()
                local clicked,hovered = hit('##gn_page'..i,x,y,w,S(48))
                if page==i or hovered then rect(imgui.GetWindowDrawList(),x,y,w,S(48),P.active,S(5)) end
                if page==i then rect(imgui.GetWindowDrawList(),x,y+S(9),S(3),S(30),P.accent,S(2)) end
                imgui.GetWindowDrawList():AddText({x+S(15),y+S(12)},page==i and P.accent or P.text,tr(c,p[1],p[2]))
                if clicked then
                    if page~=i then reset_scroll=true end
                    page=i
                end
                imgui.SetCursorScreenPos({x,y+S(54)});imgui.Dummy({w,S(1)})
            end
            imgui.Spacing();imgui.Separator();imgui.Spacing()
            if imgui.Button(tr(c,'単数テスト','Test single'),{S(188),0}) then test(1,1) end
            if imgui.Button(tr(c,'複数個テスト','Test quantity'),{S(188),0}) then test(1,12) end
            if imgui.Button(tr(c,'ギル獲得テスト','Test gil gain'),{S(188),0}) then test_gil() end
            if imgui.Button(tr(c,'連続テスト','Test burst'),{S(188),0}) then test(c.max_boxes+2) end
            if imgui.Button(tr(c,'表示を消去','Clear boxes'),{S(188),0}) then clear() end
        end
        imgui.EndChild();imgui.SameLine()
        if imgui.BeginChild('##gn_content',{0,height},false) then
            if reset_scroll then imgui.SetScrollY(0);reset_scroll=false end
            imgui.Text(tr(c,pages[page][1],pages[page][2]));imgui.Separator();imgui.Spacing()
            local p=pages[page]
            imgui.TextWrapped(tr(c,p.notes[1],p.notes[2]))
            imgui.Spacing()
            for _,row in ipairs(pages[page].rows) do draw_row(c,row,changed) end
            imgui.Separator()
            imgui.TextWrapped(tr(c,'表示中 / 入手通知数: ','Visible / acquisitions: ') .. status())
            imgui.TextWrapped(tr(c,'変更は自動保存されます。',
                'Changes save per character. Use the test buttons to preview.'))
        end
        imgui.EndChild()
    end
    -- Escape and outside clicks are handled by ImGui's native popup stack.
    if M.opened[1] then select.finish() else select.close() end
    imgui.End()
    imgui.PopStyleVar(5);imgui.PopStyleColor(#colors)
    if font then imgui.PopFont() end
end
return M
