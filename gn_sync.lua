-- Inventory initialisation is independent of the character entering the world.
-- A 0x01D with Flag=1 and an empty completion bitmap can precede the real list.
local packets=require('gn_packets')
local M={}
local function expected_bags(capacity)
    if type(capacity)~='string' or #capacity<22 then return nil end
    local result,count={},0
    for bag=0,17 do
        if capacity:byte(5+bag)>0 then result[bag]=true;count=count+1 end
    end
    return count>0 and result or nil
end
function M.bags_ready(data,expected)
    if type(data)~='string' or #data<12 then return false end
    for bag=0,17 do
        if not expected or expected[bag] then
            local byte=data:byte(9+math.floor(bag/8))
            if math.floor(byte/2^(bag%8))%2~=1 then return false end
        end
    end
    return true
end
function M.complete(data,expected)
    return packets.uint(data,4,1)==1 and packets.uint(data,5,1)==18 and M.bags_ready(data,expected)
end
function M.new(api,tracker,record)
    local self={}
    record=record or function()end
    local function last(id)
        if not api.packets or not api.packets.last then return nil end
        local ok,data,at=pcall(api.packets.last,true,id)
        if ok and type(data)=='string' and type(at)=='number' then return data,at end
    end
    function self.reset(reason)
        tracker.reset()
        self.last_activity=api.time.clock();self.epoch=self.last_activity
        self.expected=nil;self.confirmed=false;self.strict=true
        record('SYNC waiting: '..reason)
    end
    function self.start(reason)
        self.reset(reason)
        local capacity,capacity_at=last(0x01C)
        local _,zone_at=last(0x00A)
        local finished,finished_at=last(0x01D)
        self.expected=expected_bags(capacity)
        -- A completion from the previous zone/character cannot initialise this session.
        self.epoch=math.max(capacity_at or 0,zone_at or 0)
        self.strict=capacity_at~=nil or zone_at~=nil or finished_at~=nil
        self.confirmed=finished_at~=nil and finished_at>=self.epoch and M.complete(finished,self.expected)
        -- Always let the game consume packets and finish the load handler before reading slots.
        self.last_activity=api.time.clock()
        for _,id in ipairs({0x01C,0x01D,0x01E,0x01F,0x020}) do
            local _,at=last(id)
            if at then self.last_activity=math.max(self.last_activity,at) end
        end
    end
    function self.receive(id,data)
        local now=api.time.clock()
        if id==0x01C then
            if type(data)~='string' or #data<22 then return end
            self.reset('capacity');self.expected=expected_bags(data)
        elseif id==0x01D then
            if type(data)~='string' or #data<12 then return end
            if tracker.ready and not M.bags_ready(data,self.expected) then
                local expected=self.expected
                self.reset('incomplete bags');self.expected=expected
            end
            if not tracker.ready then
                self.strict=true;self.last_activity=now
                self.confirmed=now>=self.epoch and M.complete(data,self.expected)
            end
        elseif id==0x01E or id==0x01F or id==0x020 then
            self.last_activity=now
            tracker.receive(id,data,now)
        end
    end
    function self.update(available)
        if tracker.ready or not available then return end
        local quiet=api.time.clock()-self.last_activity
        -- Known initialisation must finish, even if the server pauses for several seconds.
        -- Only an API with no cached session/inventory evidence uses the quiet fallback.
        if not ((self.confirmed and quiet>=.35) or (not self.strict and quiet>=3)) then return end
        local inventory=api.game.container(0)
        if not inventory or type(inventory.capacity)~='number' or inventory.capacity<1 then return end
        tracker.seed(function(bag)return bag==0 and inventory or api.game.container(bag)end)
        record('BASELINE ready: '..(self.confirmed and 'completed bags' or 'no-history quiet fallback'))
    end
    return self
end
return M
