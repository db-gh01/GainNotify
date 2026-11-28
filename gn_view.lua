local cfg=require('gn_config')
local format=require('gn_format')
local inline=require('gn_inline')
local background=require('gn_background')
local motion=require('gn_stack')
local GIL_ID=require('gn_packets').GIL_ID
local M={}
function M.new(api,items)
    local self={}
    function self.create(id,count)
        return {id=id,count=count,parts={},box=api.ui.text({visible=false,padding=0,block_mouse=false,color_codes=false})}
    end
    function self.destroy(b)
        for _,part in ipairs(b.parts) do part.object:destroy() end
        b.box:destroy()
    end
    function self.hide(b)
        for _,part in ipairs(b.parts) do part.object:hide() end
    end
    function self.prepare(b,c,revision)
        if b.revision==revision then return end
        local tokens
        if b.id==GIL_ID then tokens=format.parse(c.format_gil,'',b.count,'gil')
        else tokens=format.parse(format.select(c,b.count),items.name(b.id,c.item_language),b.count) end
        local style={font=c.font,size=c.size,bold=c.bold,italic=c.italic,
            color=cfg.hex(c.color),stroke=c.stroke,stroke_color=cfg.hex(c.stroke_color),
            padding=0,background='#00000000',color_codes=false}
        b.box:set(style);b.box.text='M'
        local text_height=b.box.height
        b.box.text='M\nM'
        local pitch=math.max(1,b.box.height-text_height)
        local file
        for _,token in ipairs(tokens) do
            if token.kind=='icon' then
                file=b.id==GIL_ID and api.paths.addon..'/image/gil.png' or items.icon(b.id)
                break
            end
        end
        b.padding=c.max_width>0 and math.min(c.padding,(c.max_width-1)*.5) or c.padding
        local available=c.max_width>0 and math.max(1,c.max_width-2*b.padding) or 0
        local measured={}
        local function measure(text)
            if not measured[text] then b.box.text=text;measured[text]=b.box.width end
            return measured[text]
        end
        b.layout=inline.layout(tokens,available,measure,text_height,pitch,c,file~=nil)
        b.box:hide()
        for i,part in ipairs(b.layout.parts) do
            local old=b.parts[i]
            if old and old.kind~=part.kind then old.object:destroy();old=nil end
            local object=old and old.object
            if part.kind=='text' then
                local props={}
                for k,v in pairs(style) do props[k]=v end
                props.text=part.text;props.visible=false;props.block_mouse=false
                if object then object:set(props) else object=api.ui.text(props) end
            else
                local props={file=file,width=c.icon_size,height=c.icon_size,visible=false,block_mouse=false}
                if object then object:set(props) else object=api.ui.image(props) end
            end
            part.object=object;b.parts[i]=part
        end
        for i=#b.parts,#b.layout.parts+1,-1 do b.parts[i].object:destroy();b.parts[i]=nil end
        b.width=math.max(c.min_width,b.layout.width+2*b.padding)
        b.height=b.layout.height+2*b.padding
        -- Only the background body contributes to stack spacing.
        b.total_height=b.height
        b.revision=revision
    end
    function self.draw(b,c,now,index)
        local dx,dy,opacity=motion.animation(b,c,now)
        local x,y=c.x+dx,b.y+dy
        background.draw(api.imgui.GetBackgroundDrawList(),c,x,y,b.width,b.height,opacity)
        for _,part in ipairs(b.parts) do
            part.object:set({x=x+b.padding+part.x,y=y+b.padding+part.y,layer=index*4+1,opacity=opacity})
            part.object:show()
        end
    end
    return self
end
return M
