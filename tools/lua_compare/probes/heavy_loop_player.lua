-- Etap 12: pętla dłuższa niż limit instrukcji na wywołanie (ponad 200 mln instrukcji), kompilowana przez LuaJIT.
local frames = 0
return {
  engineHandlers = {
    onUpdate = function()
      frames = frames + 1
      if frames == 20 then
        local acc = 0
        for r = 1, 600 do
          for i = 1, 100000 do acc = (acc + i * r) % 1000003 end
        end
        print('RLF_LUA heavy {"acc":' .. acc .. '}')
      elseif frames == 40 then
        print('RLF_LUA DONE')
      end
    end,
  },
}
