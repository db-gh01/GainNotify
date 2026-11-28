addon.name='gainnotify'
addon.author='Codex'
addon.version='0.3.0'
addon.desc=''

local cfg=require('gn_config')
local ui=require('gn_ui')
local packets=require('gn_packets')
local store=vana.settings.register({name='settings',scope='character',defaults=cfg.defaults()})
local migrate_appearance=store.data.background_edge~=nil or store.data.pattern~=nil
    or store.data.show_icon~=nil or store.data.show_count~=nil
local config=cfg.normalize(store.data)
local items=require('gn_items').new(vana)
local view=require('gn_view').new(vana,items)
local stack=require('gn_stack').new(view.destroy)
local revision,dirty,received=1,migrate_appearance and vana.time.clock()+.5 or nil,0
local pending_test
local diagnostic={enabled=false,lines={}}
local relevant={[0x00A]=true,[0x00B]=true,[0x01C]=true,[0x01D]=true,[0x01E]=true,[0x01F]=true,[0x020]=true,
    [0x027]=true,[0x029]=true,[0x030]=true,[0x032]=true,[0x034]=true,[0x037]=true,[0x0D2]=true,[0x0D3]=true}
local function notification_enabled(id)
    if id==packets.GIL_ID then return config.gil_enabled end
    return config.enabled
end
local function record(line)
    if not diagnostic.enabled then return end
    if #diagnostic.lines>=800 then table.remove(diagnostic.lines,1) end
    diagnostic.lines[#diagnostic.lines+1]=('%.3f %s'):format(vana.time.clock(),line)
end
local function add(id,count)
    received=received+1
    record(('GAIN id=%d count=%d'):format(id,count))
    if not notification_enabled(id) then return end
    stack.add(view.create(id,count),config,vana.time.clock())
end
local tracker=packets.new(add)
local synchronizer=require('gn_sync').new(vana,tracker,record)
local function changed()
    cfg.normalize(config);revision=revision+1;dirty=vana.time.clock()+.5
end
local function save()
    if dirty and store.ready then
        local ok,err=store:save()
        if ok then dirty=nil else print('[GainNotify] '..tostring(err));dirty=vana.time.clock()+5 end
    end
end
local function clear_notifications()
    pending_test=nil;stack.clear()
end
local function reset_tracking()
    clear_notifications();synchronizer.reset('session')
    cfg.normalize(config);revision=revision+1
end
local function test_item(index,total,quantity,now)
    stack.add(view.create(4096+(index-1)%8,quantity or (total==1 and 1 or (index==1 and 3 or 1))),config,now)
end
local function test(count,quantity)
    local total=math.max(1,math.min(22,math.floor(tonumber(count) or 1)))
    local now=vana.time.clock()
    pending_test=nil
    if not config.enabled then return end
    test_item(1,total,quantity,now)
    if total>1 then
        pending_test={index=2,total=total,quantity=quantity,at=now+.5}
    end
end
local function test_gil()
    pending_test=nil
    if not config.gil_enabled then return end
    stack.add(view.create(packets.GIL_ID,1234),config,vana.time.clock())
end
local function reset_settings()
    local ok,err=store:reset()
    if not ok then print('[GainNotify] '..tostring(err));return end
    cfg.normalize(config);clear_notifications();ui.reset_inputs();changed()
    print(config.language=='JP' and '[GainNotify] 設定を初期化しました。' or '[GainNotify] Settings reset.')
end
vana.events.on('load',function()
    ui.initialize()
    synchronizer.start('load')
end)
vana.events.on('unload',function()save();clear_notifications()end)
for _,event in ipairs({'logout','zone_out'}) do
    vana.events.on(event,reset_tracking)
end
for _,event in ipairs({'login','zone_change'}) do
    vana.events.on(event,function()
        reset_tracking();synchronizer.start(event)
    end)
end
vana.events.on('packet_in',function(e)
    if diagnostic.enabled and relevant[e.id] then
        if e.data then record(('IN %03X blocked=%s injected=%s %s'):format(e.id,tostring(e.blocked),tostring(e.injected),
            e.data:gsub('.',function(c)return ('%02X'):format(c:byte())end))) end
    end
    if e.blocked or e.injected then return end
    if e.id==0x00A or e.id==0x00B then reset_tracking();return end
    if e.id==0x01C or e.id==0x01D or e.id==0x01E or e.id==0x01F or e.id==0x020 then
        synchronizer.receive(e.id,e.data)
    end
end)
vana.events.on('packet_out',function(e)
    if diagnostic.enabled and e.id==0x029 and e.data then
        record(('OUT 029 %s'):format(e.data:gsub('.',function(c)return ('%02X'):format(c:byte())end)))
    end
end)
vana.events.on('present',function()
    local now=vana.time.clock()
    cfg.normalize(config)
    local available=vana.game.self()~=nil and not vana.game.zoning()
    synchronizer.update(available)
    tracker.flush(now)
    ui.draw(config,changed,test,clear_notifications,function()return #stack.entries..' / '..received end,test_gil)
    -- Remove disabled types before layout so they leave no gaps or hidden backlog.
    for i=#stack.entries,1,-1 do
        if not notification_enabled(stack.entries[i].id) then
            view.destroy(table.remove(stack.entries,i))
        end
    end
    stack.expire(now)
    if pending_test then
        if not available or not config.enabled then pending_test=nil
        elseif now>=pending_test.at then
            test_item(pending_test.index,pending_test.total,pending_test.quantity,now)
            pending_test.index=pending_test.index+1
            if pending_test.index>pending_test.total then pending_test=nil
            else pending_test.at=now+.5 end -- Keep spacing even after a slow frame; never catch up in one burst.
        end
    end
    stack.trim(config.max_boxes)
    for _,b in ipairs(stack.entries) do view.prepare(b,config,revision) end
    stack.layout(config,now)
    for i,b in ipairs(stack.entries) do
        if available and notification_enabled(b.id) then view.draw(b,config,now,i) else view.hide(b) end
    end
    if dirty and now>=dirty then save() end
end)
vana.events.on('command',function(e)
    local cmd,args=e.command:match('^/([^%s]+)%s*(.-)%s*$')
    if not cmd or (cmd:lower()~='gainnotify' and cmd:lower()~='gn') then return end
    local action=args:lower()
    if action=='' or action=='settings' then ui.opened[1]=not ui.opened[1];if not ui.opened[1] then save() end
    elseif action=='close' then ui.opened[1]=false;save()
    elseif action=='test' then test(1)
    elseif action=='test multiple' then test(1,12)
    elseif action=='test gil' then test_gil()
    elseif action=='test burst' then test(config.max_boxes+2)
    elseif action=='clear' then clear_notifications()
    elseif action=='resetconfig' then reset_settings()
    elseif action=='on' or action=='off' then
        config.enabled=action=='on';config.gil_enabled=config.enabled
        changed();if not config.enabled then clear_notifications() end
    elseif action=='status' then print(('[GainNotify] tracking=%s visible=%d acquisitions=%d'):format(
        tostring(tracker.ready),#stack.entries,received))
    elseif action=='debug on' then diagnostic.enabled=true;diagnostic.lines={};record('START');print('[GainNotify] Packet diagnostics enabled.')
    elseif action=='debug off' then record('STOP');diagnostic.enabled=false
    elseif action=='debug dump' then
        local path=vana.paths.addon..'/debug_packets.log'
        local ok,err=vana.fs.write(path,table.concat(diagnostic.lines,'\n')..'\n')
        print('[GainNotify] '..(ok and path or tostring(err)))
    else print('[GainNotify] /gn [settings | test [burst|multiple|gil] | clear | resetconfig | on | off | status | debug on/off/dump | close]') end
    return true
end)
