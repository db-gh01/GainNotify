-- Native popup list, following vana/draw.lua M.dropdown. Submit controls in
-- their panes, then finish in the settings root after EndChild. Child-owned
-- popups can render behind the settings background in VanaCore.
local M={}
function M.new(imgui)
    local self={}
    local active,cancelled,requests
    function self.begin_frame() requests={} end
    function self.close() if active then cancelled=true end end
    function self.button(id,value,options,width,choose,scale)
        local s=scale or 1
        local label=tostring(value)
        local list_width=width
        for _,o in ipairs(options) do
            if o[1]==value then label=o[2] end
            list_width=math.max(list_width,math.min(360*s,imgui.CalcTextSize(o[2])+36*s))
        end
        -- A recessed field with left-aligned text and a drawn chevron, like
        -- vana's dropdown. Keep a native button for focus/keyboard handling.
        imgui.PushStyleColor(21,{14/255,16/255,23/255,1})
        imgui.PushStyleColor(22,{31/255,35/255,52/255,1})
        imgui.PushStyleColor(23,{27/255,35/255,64/255,1})
        imgui.PushStyleColor(5,{39/255,43/255,60/255,1})
        imgui.PushStyleVar(12,4*s)
        imgui.PushStyleVar(13,1)
        local clicked=imgui.Button('###'..id:gsub('^#+',''),{width,imgui.GetFrameHeight()})
        imgui.PopStyleVar(2);imgui.PopStyleColor(4)
        local x,y=imgui.GetItemRectMin()
        local right,bottom=imgui.GetItemRectMax()
        local dl=imgui.GetWindowDrawList()
        local open=active and active.id==id and not cancelled
        if open or imgui.IsItemHovered() then
            dl:AddRect({x,y},{right,bottom},0xFFB35C3E,4*s,0,1)
        end
        local _,text_h=imgui.CalcTextSize(label)
        dl:PushClipRect({x+8*s,y},{right-28*s,bottom},true)
        dl:AddText({x+8*s,(y+bottom-text_h)/2},0xFFD0C1BD,label)
        dl:PopClipRect()
        local cx,cy=right-14*s,(y+bottom)/2
        local direction=open and -1 or 1
        dl:AddLine({cx-4*s,cy-2*s*direction},{cx,cy+2*s*direction},0xFF95807B,1.5*s)
        dl:AddLine({cx,cy+2*s*direction},{cx+4*s,cy-2*s*direction},0xFF95807B,1.5*s)
        requests[#requests+1]={id=id,value=value,options=options,width=list_width,
            choose=choose,scale=s,x=x,y=y,bottom=bottom,clicked=clicked}
    end
    -- OpenPopup and BeginPopup must share the root window's ID scope. Keeping
    -- both here also makes page changes close a popup whose control disappeared.
    function self.finish()
        local current
        for _,request in ipairs(requests) do
            if active and request.id==active.id then current=request end
            if request.clicked then
                imgui.OpenPopup(request.id..'.list')
                active,cancelled,current=request,false,request
                break
            end
        end
        if not active then return end
        if not current then cancelled=true else active=current end
        local id,value,options,choose=active.id,active.value,active.options,active.choose
        local s,x,y,bottom,list_width=active.scale,active.x,active.y,active.bottom,active.width
        local popup=id..'.list'
        local open=imgui.IsPopupOpen(popup)
        if not open then active,cancelled=nil,false;return end
        local top=bottom+2*s
        local max_h=math.min(420*s,(#options*34+16)*s)
        local up=false
        local ok,io=pcall(imgui.GetIO)
        if ok and io and io.DisplaySize and io.DisplaySize.y>0 then
            local below,above=io.DisplaySize.y-top-10*s,y-12*s
            up=below<max_h and above>below
            max_h=math.max(1,math.min(max_h,up and above or below))
        end
        imgui.SetNextWindowPos({x,up and y-2*s or top},0,{0,up and 1 or 0})
        imgui.SetNextWindowSizeConstraints({list_width,0},{list_width,max_h})
        -- Match vana's popup styling instead of inheriting the parent pane.
        imgui.PushStyleColor(4,{.09,.07,.07,1})
        imgui.PushStyleColor(2,{.09,.07,.07,1})
        imgui.PushStyleVar(2,{10*s,8*s})
        imgui.PushStyleVar(3,5*s)
        imgui.PushStyleVar(4,1)
        imgui.PushStyleVar(9,5*s)
        imgui.PushStyleVar(10,1)
        imgui.PushStyleVar(14,{8*s,8*s})
        if imgui.BeginPopup(popup) then
            if cancelled then
                imgui.CloseCurrentPopup();active,cancelled=nil,false
            else
                for i,o in ipairs(options) do
                    if imgui.Selectable(o[2]..'##gn_option_'..id:gsub('^#+','')..'_'..i,
                        o[1]==value,0,{0,26*s}) then
                        imgui.CloseCurrentPopup();active,cancelled=nil,false
                        if o[1]~=value then choose(o[1]) end
                        break
                    end
                end
            end
            imgui.EndPopup()
        end
        imgui.PopStyleVar(6)
        imgui.PopStyleColor(2)
    end
    return self
end
return M
