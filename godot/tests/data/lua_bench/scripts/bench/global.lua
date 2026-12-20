local ticks = 0
return { eventHandlers = { bench_tick = function(d) ticks = ticks + 1 end },
         engineHandlers = { onSave = function() return { ticks = ticks } end } }
