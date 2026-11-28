-- Native ImGui background draw list, behind the native text and item icons.
-- Gradient corner bands follow the rounded contour; the centre is a single quad.
local M={}
local function mix(a,b,t)
    return {a[1]+(b[1]-a[1])*t,a[2]+(b[2]-a[2])*t,
        a[3]+(b[3]-a[3])*t,a[4]+(b[4]-a[4])*t}
end
local function packed(c,opacity)
    local function byte(v)return math.floor(math.max(0,math.min(1,v))*255+.5)end
    return byte(c[1])+byte(c[2])*256+byte(c[3])*65536+byte(c[4]*opacity)*16777216
end
function M.sample(c,u,v)
    if c.background_gradient=='none' then return c.background end
    return mix(c.background,c.background_to,c.background_gradient=='horizontal' and u or v)
end
function M.draw(dl,c,x,y,w,h,opacity)
    if opacity<=0 or w<=0 or h<=0 then return end
    local r=math.min(c.corner_radius,w*.5,h*.5)
    local t=c.border_color[4]>0 and c.border_width or 0
    -- Non-overlapping outline rings provide a soft falloff around the rounded frame.
    local spread=c.feather_range
    if spread>0 then
        local color=M.sample(c,.5,.5)
        local rings=math.ceil(spread)
        for i=rings,1,-1 do
            local inner=(i-1)*spread/rings
            local outer=i*spread/rings
            local distance=(inner+outer)*.5
            local offset=t+distance
            local alpha=(1-distance/spread)^2*.55*opacity
            dl:AddRect({x-offset,y-offset},{x+w+offset,y+h+offset},packed(color,alpha),
                r+offset,0,outer-inner)
        end
    end
    if c.background_gradient=='none' then
        dl:AddRectFilled({x,y},{x+w,y+h},packed(c.background,opacity),r)
    else
        local function colour(u,v)return packed(M.sample(c,u,v),opacity)end
        local function band(top,bottom,inset)
            local u0,u1=inset/w,1-inset/w
            local v0,v1=top/h,bottom/h
            dl:AddRectFilledMultiColor({x+inset,y+top},{x+w-inset,y+bottom},
                colour(u0,v0),colour(u1,v0),colour(u1,v1),colour(u0,v1))
        end
        if r>0 then
            local n=math.ceil(r)
            for i=0,n-1 do
                local a,b=i*r/n,(i+1)*r/n
                local cy=r-(a+b)*.5
                local inset=r-math.sqrt(math.max(0,r*r-cy*cy))
                band(a,b,inset);band(h-b,h-a,inset)
            end
        end
        if h>2*r then band(r,h-r,0) end
    end
    -- Centre the stroke outside the body so alpha stays independent of the fill.
    if t>0 then
        dl:AddRect({x-t*.5,y-t*.5},{x+w+t*.5,y+h+t*.5},packed(c.border_color,opacity),r+t*.5,0,t)
    end
end
return M
