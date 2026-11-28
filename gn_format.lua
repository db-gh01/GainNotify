-- Literal templates only: no Lua evaluation or recursive expansion of item names.
local M={}
function M.parse(template,name,quantity,kind)
    local tokens={}
    local function text(value)
        if value=='' then return end
        local last=tokens[#tokens]
        if last and last.kind=='text' then last.text=last.text..value
        else tokens[#tokens+1]={kind='text',text=value} end
    end
    local at=1
    while at<=#template do
        local dollar=template:find('$',at,true)
        if not dollar then text(template:sub(at));break end
        text(template:sub(at,dollar-1))
        if template:sub(dollar+1,dollar+1)=='$' then
            text('$');at=dollar+2
        elseif template:sub(dollar+1,dollar+1)=='{' then
            local closing=template:find('}',dollar+2,true)
            if not closing then text(template:sub(dollar));break end
            local variable=template:sub(dollar+2,closing-1)
            if variable=='gil' and kind=='gil' then text(tostring(quantity))
            elseif variable=='name' and kind~='gil' then text(name)
            elseif variable=='qty' then text(tostring(quantity))
            elseif variable=='icon' then tokens[#tokens+1]={kind='icon'}
            else text(template:sub(dollar,closing)) end
            at=closing+1
        else
            text('$');at=dollar+1
        end
    end
    return tokens
end
function M.select(c,quantity)return quantity==1 and c.format_single or c.format_multiple end
return M
