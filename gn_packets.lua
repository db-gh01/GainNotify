-- Byte offsets below include FFXI's four-byte packet header (Lua strings are 1-based).
-- Layout reference: windower/libs/packets/fields.lua, incoming 0x01D..0x020.
local M={GIL_ID=65535}
function M.uint(s,offset,n)
    if type(s)~='string' or #s<offset+n then return nil end
    local value=0
    for i=n-1,0,-1 do value=value*256+s:byte(offset+i+1) end
    return value
end
function M.decode(id,s)
    local count=M.uint(s,4,4)
    if id==0x01E and M.uint(s,10,1) then
        return {count=count,bag=M.uint(s,8,1),slot=M.uint(s,9,1)}
    elseif id==0x01F and M.uint(s,12,1) then
        return {count=count,id=M.uint(s,8,2),bag=M.uint(s,10,1),slot=M.uint(s,11,1)}
    elseif id==0x020 and M.uint(s,16,1) then
        return {count=count,id=M.uint(s,12,2),bag=M.uint(s,14,1),slot=M.uint(s,15,1)}
    end
end
function M.new(acquired)
    local self={ready=false,slots={},pending={}}
    function self.reset()
        self.ready=false;self.slots={};self.pending={};self.first=nil;self.last=nil;self.gil=nil
    end
    function self.seed(container)
        self.reset()
        for bag=0,17 do
            local b=container(bag) or {}
            if bag==0 and b[0] and b[0].id==M.GIL_ID then self.gil=b[0].count end
            for slot=1,math.min(255,(b.capacity or 0)-1) do
                local item=b[slot]
                self.slots[bag*256+slot]={id=item and item.id or 0,count=item and item.count or 0}
            end
        end
        self.ready=true
    end
    local function delta(id,n,bag,now)
        if not id or id==0 or n==0 then return end
        self.pending[#self.pending+1]={id=id,count=n,bag=bag}
        self.first=self.first or now;self.last=now
    end
    function self.receive(id,data,now)
        if not self.ready then return end
        local p=M.decode(id,data)
        if not p or p.bag>17 or p.slot>255 then return end
        -- Inventory slot 0 is gil. Count is the new balance, not a gain amount.
        if p.slot==0 then
            if p.bag~=0 or (p.id~=nil and p.id~=M.GIL_ID) then return end
            local previous=self.gil
            self.gil=p.count
            if previous~=nil and p.count>previous then delta(M.GIL_ID,p.count-previous,0,now) end
            return
        end
        local key=p.bag*256+p.slot
        local old=self.slots[key]
        -- A count-only update cannot identify an unknown slot. Establish it with 0x01F/020 first.
        local item=p.id or (old and old.id)
        if not item or item==M.GIL_ID then return end
        if old and old.id==item then
            delta(item,p.count-old.count,p.bag,now)
        else
            if old then delta(old.id,-old.count,p.bag,now) end
            delta(item,p.count,p.bag,now)
        end
        self.slots[key]={id=p.count>0 and item or 0,count=p.count}
    end
    function self.flush(now,force)
        if not self.first then return end
        -- Reconcile reordered source/destination and stack-sorting packets before notifying.
        if not force and now-self.last<.35 and now-self.first<1.5 then return end
        -- Keep decreases from all bags so transfers into Inventory cancel out.
        -- Only increases in bag 0 (Inventory) are notification candidates.
        local losses={}
        for _,p in ipairs(self.pending) do
            if p.count<0 then losses[p.id]=(losses[p.id] or 0)-p.count end
        end
        local pending=self.pending;self.pending={};self.first=nil;self.last=nil
        for _,p in ipairs(pending) do
            if p.count>0 and p.bag==0 then
                local cancelled=math.min(p.count,losses[p.id] or 0)
                losses[p.id]=(losses[p.id] or 0)-cancelled
                if p.count>cancelled then acquired(p.id,p.count-cancelled) end
            end
        end
    end
    return self
end
return M
