-- Stock a couple more staves in the staff stores, to make up for the wider
-- variety of staves this addon adds.
local staff_filter = {type = 'weapon', subtype = 'staff', id = true, tome_drops = 'store'}

for _, store_name in ipairs{'STAFF_WEAPON', 'GATES_STAFF_WEAPON'} do
	local def = loading_list[store_name]
	local store = def and def.store
	if store then
		-- A store picks one of its filters at random for each item, so a
		-- function (one filter) becomes a list we can add to.
		if type(store.filters) == 'function' then
			store.filters = {store.filters()}
		end
		store.filters = store.filters or {}
		table.insert(store.filters, table.clone(staff_filter))
		store.nb_fill = (store.nb_fill or 4) + 2
	end
end
