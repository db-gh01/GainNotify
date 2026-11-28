-- Queue and motion are independent of UI objects, for deterministic packet-burst tests.
local M={}
local function clamp(t)return math.max(0,math.min(1,t))end
local function ease(t)return 1-(1-clamp(t))^3 end
function M.new(release)
    local self={entries={}}
    function self.clear()
        for _,b in ipairs(self.entries) do release(b) end
        self.entries={}
    end
    function self.trim(maximum)
        while #self.entries>maximum do release(table.remove(self.entries,1)) end
    end
    function self.add(b,c,now)
        b.start=now;b.expires=now+c.duration;b.lifetime=c.duration
        self.entries[#self.entries+1]=b
        -- Expire and dispose oldest immediately: the maximum applies during transitions too.
        self.trim(c.max_boxes)
    end
    function self.expire(now)
        for i=#self.entries,1,-1 do
            if now>=self.entries[i].expires then release(table.remove(self.entries,i)) end
        end
    end
    function self.layout(c,now)
        local y=c.y
        local first,last,step=1,#self.entries,1
        if c.stack=='push' then first,last,step=#self.entries,1,-1 end
        for i=first,last,step do
            local b=self.entries[i]
            if c.stack=='push' and i~=first then y=y-b.total_height-c.gap end
            if b.target~=y then
                b.from=b.y or y;b.target=y;b.move_start=now
            end
            b.y=b.from+(y-b.from)*(c.move_time>0 and ease((now-b.move_start)/c.move_time) or 1)
            if c.stack=='below' then y=y+b.total_height+c.gap end
        end
    end
    return self
end
local vectors={up={0,-1},down={0,1},left={-1,0},right={1,0},none={0,0}}
function M.animation(b,c,now)
    local age,remaining=now-b.start,b.expires-now
    local half=b.lifetime*.5
    local enter=math.min(c.slide_duration,half)
    local exit=math.min(c.slide_duration,half)
    local entering=1-ease(age/enter)
    local leaving=ease(1-remaining/exit)
    local a,z=vectors[c.slide_in],vectors[c.slide_out]
    local opacity=1
    if c.fade_in>0 then opacity=math.min(opacity,clamp(age/math.min(c.fade_in,half))) end
    if c.fade_out>0 then opacity=math.min(opacity,clamp(remaining/math.min(c.fade_out,half))) end
    return (a[1]*entering+z[1]*leaving)*c.slide_distance,
        (a[2]*entering+z[2]*leaving)*c.slide_distance,opacity
end
return M
