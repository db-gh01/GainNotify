local M={}
local uint=require('gn_packets').uint
local function le(value,n)
    local s={};for i=1,n do s[i]=string.char(value%256);value=math.floor(value/256) end
    return table.concat(s)
end
-- VanaCore returns the decoded DAT image: type byte + 16-byte name + DIB + palette + indices.
-- Convert palette alpha (0..128) to normal BGRA and store a BMP V4 with explicit alpha masks.
function M.bitmap(raw)
    if type(raw)~='string' then return nil end
    if raw:sub(1,2)=='BM' or raw:sub(1,8)=='\137PNG\13\10\26\10' then return raw end
    if raw:byte(1)~=0x91 or uint(raw,17,4)~=40 or uint(raw,31,2)~=8 then return nil end
    local w,h=uint(raw,21,4),uint(raw,25,4)
    if not w or not h or w<1 or w>256 or h<1 or h>256 then return nil end
    local stride=math.floor((w+3)/4)*4
    if #raw<1081+stride*h then return nil end
    local palette={}
    for i=0,255 do
        local at=58+i*4
        local b,g,r,a=raw:byte(at,at+3)
        palette[i]=string.char(b,g,r,math.min(255,a*2))
    end
    local pixels={}
    for y=0,h-1 do
        for x=0,w-1 do pixels[#pixels+1]=palette[raw:byte(1082+y*stride+x)] end
    end
    local size=w*h*4
    local header='BM'..le(122+size,4)..le(0,4)..le(122,4)
    local dib=le(108,4)..le(w,4)..le(h,4)..le(1,2)..le(32,2)..le(3,4)..le(size,4)
        ..string.rep('\0',16)..le(0x00FF0000,4)..le(0x0000FF00,4)..le(0x000000FF,4)
        ..le(0xFF000000,4)..le(0x73524742,4)..string.rep('\0',48)
    return header..dib..table.concat(pixels)
end
function M.new(api)
    local self={icons={},names={}}
    local ffi
    pcall(function()
        ffi=require('ffi')
        -- Only the resource header up to Name is needed. Layout matches the resource manager's IItem.
        ffi.cdef[[
        typedef struct { uint16_t id; int8_t level; uint8_t unknown; } gn_mon_ability;
        typedef struct {
          uint32_t Id; uint16_t Flags,StackSize,Type,ResourceId,Targets,Level,Slots,Races;
          uint32_t Jobs; uint16_t SuperiorLevel,ShieldSize; uint8_t MaxCharges;
          uint16_t CastTime,CastDelay; uint32_t RecastDelay; uint16_t BaseItemId,ItemLevel,Damage,Delay,DPS;
          uint8_t Skill,JugSize; uint32_t WeaponUnknown; uint8_t Range,AreaRange,AreaShapeType,AreaCursorTargetType;
          uint16_t Element; uint32_t Storage,AttachmentFlags; uint16_t InstinctCost,MonstrosityId;
          char MonstrosityName[32]; uint8_t MonstrosityData[10]; gn_mon_ability MonstrosityAbilities[16];
          uint16_t PuppetSlotId; uint32_t PuppetElements; uint8_t SlipData[70];
          uint16_t UsableData0; uint32_t UsableData1,UsableData2,Article; const char* Name[3];
        } gn_item_names;
        ]]
    end)
    function self.name(id,language)
        local key=id..language
        if self.names[key] then return self.names[key] end
        local row=api.gamedata.items[id]
        local name=row and row.name or ('Item #'..id)
        if language=='JP' and ffi then
            pcall(function()
                local item=api.ashita.item(id)
                if not item then return end
                local p=ffi.cast('gn_item_names*',item)
                for _,index in ipairs({1,0}) do
                    if p.Name[index]~=nil then
                        local raw=ffi.string(p.Name[index])
                        if raw~='' then name=api.encoding.from_shift_jis(raw);break end
                    end
                end
            end)
        end
        self.names[key]=name
        return name
    end
    function self.icon(id)
        if self.icons[id]~=nil then return self.icons[id] or nil end
        self.icons[id]=false
        local ok,path=pcall(function()
            local raw=api.ashita.item_icon(id)
            local data=M.bitmap(raw)
            if not data then return nil end
            local folder=api.paths.addon..'/cache'
            if not api.fs.create_dir(folder) and not api.fs.is_dir(folder) then return nil end
            local file=folder..'/'..id..(data:sub(1,2)=='BM' and '.bmp' or '.png')
            local saved=api.fs.write(file,data)
            if saved then return file end
        end)
        if ok and path then self.icons[id]=path;return path end
    end
    return self
end
return M
