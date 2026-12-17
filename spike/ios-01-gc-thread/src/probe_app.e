class PROBE_APP
create make
feature
	make
			-- Keep 100,000 strings alive while making 5,000,000 short-lived ones,
			-- then check every kept string is intact and report collections.
		local
			kept: ARRAYED_LIST [STRING]
			junk: STRING
			i, bad: INTEGER
		do
			create kept.make (100_000)
			from i := 1 until i > 5_000_000 loop
				junk := "junk" + i.out
				if i \\ 50 = 0 then kept.extend ("kept" + (i // 50).out) end
				i := i + 1
			end
			from i := 1 until i > kept.count loop
				if not kept [i].same_string ("kept" + i.out) then bad := bad + 1 end
				i := i + 1
			end
			print ("probe: kept " + kept.count.out + ", damaged " + bad.out + ", collections " + gc_count.out + ", heap MB " + (heap_size // 1_000_000).out + "%N")
		end

	gc_count: INTEGER
		external "C inline use <gc.h>"
		alias "return (EIF_INTEGER) GC_get_gc_no();"
		end

	heap_size: INTEGER
		external "C inline use <gc.h>"
		alias "return (EIF_INTEGER) GC_get_heap_size();"
		end
end
