-- Rich line layout measured with the actual native font. Icons are indivisible.
local M={}
local function characters(text)
    local result={};local at=1
    while at<=#text do
        local b=text:byte(at)
        local n=b>=240 and b<=244 and 4 or b>=224 and b<=239 and 3 or b>=194 and b<=223 and 2 or 1
        for i=1,n-1 do
            local v=text:byte(at+i)
            if not v or v<128 or v>191 then n=1;break end
        end
        result[#result+1]=text:sub(at,at+n-1);at=at+n
    end
    return result
end
function M.layout(tokens,limit,measure,text_height,pitch,c,has_icon)
    limit=limit>0 and limit or math.huge
    local lines={};local line
    local function newline()
        line={parts={},width=0,height=text_height};lines[#lines+1]=line
    end
    newline()
    local function add_text(atom)
        local last=line.parts[#line.parts]
        local combined=last and last.kind=='text' and last.text..atom or atom
        local width=measure(combined)
        local gap=last and last.kind=='icon' and c.icon_gap or 0
        local advance=last and last.kind=='text' and width-last.width or gap+width
        if line.width+advance>limit and #line.parts>0 then
            newline()
            if atom:match('^%s+$') then return end
            last=nil;combined=atom;width=measure(atom);gap=0;advance=width
        end
        if width>limit and #characters(atom)>1 and not last then
            for _,ch in ipairs(characters(atom)) do add_text(ch) end
            return
        end
        if last and last.kind=='text' then last.text=combined;last.width=width
        else line.parts[#line.parts+1]={kind='text',text=atom,width=width,height=text_height,x=line.width+gap} end
        line.width=line.width+advance
    end
    for _,token in ipairs(tokens) do
        if token.kind=='icon' and has_icon then
            local last=line.parts[#line.parts]
            local gap=last and last.kind=='text' and c.icon_gap or 0
            if line.width+gap+c.icon_size>limit and #line.parts>0 then newline();gap=0 end
            line.parts[#line.parts+1]={kind='icon',width=c.icon_size,height=c.icon_size,x=line.width+gap}
            line.width=line.width+gap+c.icon_size;line.height=math.max(line.height,c.icon_size)
        elseif token.kind=='text' then
            local chars=characters(token.text:gsub('\r\n','\n'):gsub('\r','\n'))
            local word=''
            local function flush()if word~='' then add_text(word);word='' end end
            for _,ch in ipairs(chars) do
                if ch=='\n' then flush();newline()
                elseif #ch==1 and ch:byte()>=33 and ch:byte()<=126 then word=word..ch
                else flush();add_text(ch) end
            end
            flush()
        end
    end
    local parts,width,height,y={},0,0,0
    for _,row in ipairs(lines) do
        for _,part in ipairs(row.parts) do
            part.y=y+(row.height-part.height)*.5;parts[#parts+1]=part
        end
        width=math.max(width,row.width);height=math.max(height,y+row.height)
        y=y+math.max(1,row.height+(pitch-text_height)+c.line_gap)
    end
    return {parts=parts,width=width,height=height,lines=lines}
end
return M
