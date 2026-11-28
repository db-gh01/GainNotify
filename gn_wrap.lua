-- Render-width wrapping at UTF-8 code point boundaries. A native text probe
-- supplies widths so proportional fonts, stroke and kerning are respected.
local M={}
local function units(text)
    local result={}
    local at=1
    while at<=#text do
        local byte=text:byte(at)
        local count=byte>=240 and byte<=244 and 4 or byte>=224 and byte<=239 and 3
            or byte>=194 and byte<=223 and 2 or 1
        for i=1,count-1 do
            local next_byte=text:byte(at+i)
            if not next_byte or next_byte<128 or next_byte>191 then count=1;break end
        end
        result[#result+1]=text:sub(at,at+count-1);at=at+count
    end
    return result
end
local function ascii_word(s)
    return #s==1 and s:byte()>=33 and s:byte()<=126
end
function M.wrap(text,limit,measure)
    if not limit or limit<=0 then return text end
    local lines={}
    for paragraph in (text..'\n'):gmatch('(.-)\n') do
        local chars=units(paragraph)
        local function line(first,last)
            lines[#lines+1]=table.concat(chars,'',first,last)
        end
        local first=1
        if #chars==0 then line(1,0) end
        while first<=#chars do
            local low,high,fit=first,#chars,first-1
            while low<=high do
                local mid=math.floor((low+high)*.5)
                if measure(table.concat(chars,'',first,mid))<=limit then
                    fit=mid;low=mid+1
                else high=mid-1 end
            end
            if fit==#chars then line(first,fit);break end
            -- A glyph wider than the configured space still makes progress as
            -- one whole character, rather than losing bytes or looping.
            fit=math.max(first,fit)
            local split,following=fit,fit+1
            if chars[fit+1]==' ' then
                following=fit+2
            elseif chars[fit]==' ' or (chars[fit+1] and ascii_word(chars[fit]) and ascii_word(chars[fit+1])) then
                for i=fit,first+1,-1 do
                    if chars[i]==' ' and table.concat(chars,'',first,i-1):find('%S') then
                        split,following=i-1,i+1;break
                    end
                end
            end
            line(first,split)
            first=following
        end
    end
    return table.concat(lines,'\n')
end
return M
