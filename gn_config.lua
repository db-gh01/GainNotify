local M={}
function M.defaults()
    return {
        enabled=true,gil_enabled=true,language='JP',ui_scale=100,item_language='JP',
        format_single='入手: ${icon}${name}',format_multiple='入手: ${icon}${name} x ${qty}',
        format_gil='入手: ${gil}ギル',
        duration=5,x=80,y=200,stack='below',max_boxes=5,gap=10,move_time=.2,
        font='Yu Gothic',size=22,bold=false,italic=false,color={1,1,1,1},
        stroke=1.5,stroke_color={0,0,0,.9},line_gap=0,
        background={.06,.08,.13,.85},background_to={.16,.20,.32,.85},background_gradient='none',
        padding=12,min_width=280,max_width=600,
        border_width=1,border_color={.7,.75,.9,.8},feather_range=0,corner_radius=8,
        slide_in='right',slide_out='right',slide_distance=80,slide_duration=.25,
        fade_in=.2,fade_out=.3,icon_size=32,icon_gap=10,
    }
end
M.ranges={ui_scale={75,200},duration={.5,60},x={-4000,8000},y={-4000,8000},
    max_boxes={1,20},gap={0,100},move_time={0,2},size={8,72},stroke={0,6},line_gap={-20,20},
    padding={0,40},min_width={0,2000},max_width={0,2000},border_width={0,12},
    feather_range={0,64},corner_radius={0,100},
    slide_distance={0,600},slide_duration={.05,3},fade_in={0,5},fade_out={0,5},
    icon_size={16,96},icon_gap={0,40}}
local choices={language={'JP','EN'},item_language={'JP','EN'},
    stack={'below','push'},background_gradient={'none','vertical','horizontal'},
    slide_in={'none','up','down','left','right'},slide_out={'none','up','down','left','right'}}
function M.normalize(c)
    if c.pattern~=nil or c.show_icon~=nil or c.show_count~=nil then
        local icon=c.show_icon~=false and '${icon}' or ''
        local sentence=c.pattern=='sentence'
        local jp=c.item_language~='EN'
        local text=jp and (sentence and '${name}を手に入れた！' or '入手：${name}')
            or (sentence and 'You obtained ${name}!' or 'Obtained: ${name}')
        local defaults=M.defaults()
        if c.format_single==nil or c.format_single==defaults.format_single then c.format_single=icon..text end
        if c.format_multiple==nil or c.format_multiple==defaults.format_multiple then
            c.format_multiple=icon..text..(c.show_count~=false and ' ×${qty}' or '')
        end
        c.pattern=nil;c.show_icon=nil;c.show_count=nil
    end
    -- Old styles become independent controls, preserving which effects were active.
    if c.background_edge~=nil then
        local style=c.background_edge
        if style~='solid' then c.border_width=0 end
        if style~='soft' then c.feather_range=0 end
        c.corner_radius=style=='bubble' and (c.bubble_rounding or 18) or 0
        c.background_edge=nil;c.bubble_rounding=nil;c.bubble_tail_size=nil
    end
    for k,d in pairs(M.defaults()) do
        local v=c[k]
        if M.ranges[k] then
            local r=M.ranges[k]
            if type(v)~='number' or v~=v then v=d end
            c[k]=math.max(r[1],math.min(r[2],v))
        elseif type(d)=='table' then
            if type(v)~='table' then v={};c[k]=v end
            for i=1,4 do
                local n=v[i];if type(n)~='number' or n~=n then n=d[i] end
                v[i]=math.max(0,math.min(1,n))
            end
        elseif type(v)~=type(d) then c[k]=d end
    end
    for k,values in pairs(choices) do
        local valid=false;for _,v in ipairs(values) do if c[k]==v then valid=true end end
        if not valid then c[k]=M.defaults()[k] end
    end
    c.max_boxes=math.floor(c.max_boxes)
    if c.font=='' or #c.font>127 or c.font:find('%z') then c.font='Yu Gothic' end
    for _,key in ipairs({'format_single','format_multiple','format_gil'}) do
        if #c[key]>4096 or c[key]:find('%z') then c[key]=M.defaults()[key] end
    end
    if c.max_width>0 then c.min_width=math.min(c.min_width,c.max_width) end
    return c
end
function M.hex(c)
    return ('#%02X%02X%02X%02X'):format(math.floor(c[1]*255+.5),math.floor(c[2]*255+.5),
        math.floor(c[3]*255+.5),math.floor(c[4]*255+.5))
end
return M
