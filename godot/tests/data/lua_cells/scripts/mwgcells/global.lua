-- Etap 11B blok C (test_lua_cells): onNewExterior – wypisuje komórki zewnętrzne utworzone w grze.
return {
    engineHandlers = {
        onNewExterior = function(cell)
            print(string.format('MWGNEWEXT %s %d %d %s %s %s', cell.id, cell.gridX, cell.gridY, tostring(cell.isExterior),
                cell.worldSpaceId, tostring(cell.hasWater)))
        end,
    },
}
