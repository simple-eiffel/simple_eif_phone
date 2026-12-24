note
	description: "[
		Reads picture files (WebP, JPEG, PNG) into plain memory, off the drawing thread, for
		an app that draws them itself, as textures. Make one and keep it.

			create pictures.make (phone.controls)
			pictures.read (path, 1024, 1024, agent on_picture)

		Every request is answered exactly once, in the order asked: with the pixels, four bytes
		each (red, green, blue, alpha; colors already multiplied by alpha), the top row first;
		or with a null pointer when the file is not a whole picture of that size. The memory is
		given back as soon as the action returns: copy or upload it there.
	]"
	author: "Larry Rix"

class
	PHONE_PICTURES

inherit
	PHONE_CONTROL

create
	make

feature {NONE} -- Initialization

	make (a_controls: PHONE_CONTROLS)
			-- Nothing asked yet.
		do
			create waiting.make (8)
			make_control (a_controls, Control_any, Pictures_class)
			listen ("setOnPictureListener", agent told)
		ensure
			mine: controls = a_controls
			idle: waiting_count = 0
		end

feature -- Status

	waiting_count: INTEGER
			-- How many requests are not yet answered?
		do
			Result := waiting.count
		ensure
			not_negative: Result >= 0
		end

feature -- Commands

	read (a_path: READABLE_STRING_32; a_width, a_height: INTEGER; a_action: PROCEDURE [TUPLE [pixels: POINTER]])
			-- Read the picture in the file `a_path', `a_width' by `a_height' pixels.
		require
			path_given: not a_path.is_empty
			width_valid: 1 <= a_width and a_width <= Most_side
			height_valid: 1 <= a_height and a_height <= Most_side
		local
			l_memory: POINTER
			l_wire: STRING_32
		do
			last_request := last_request + 1
				-- Asked of C, not Eiffel, memory: another thread writes it, and it must not move.
			if 1 <= a_width and a_width <= Most_side and 1 <= a_height and a_height <= Most_side then
				l_memory := c_memory (a_width * a_height * 4)
			end
			waiting.force ([l_memory, a_action], last_request)
			create l_wire.make (a_path.count + 50)
			l_wire.append_integer (last_request)
			l_wire.append_character ('%N')
			l_wire.append_integer_64 (c_address (l_memory))
			l_wire.append_character ('%N')
			l_wire.append_integer (a_width)
			l_wire.append_character ('%N')
			l_wire.append_integer (a_height)
			l_wire.append_character ('%N')
			l_wire.append (a_path)
			call_text ("read", l_wire)
		ensure
			one_more: waiting_count = old waiting_count + 1
		end

feature -- Constants

	Most_side: INTEGER = 4096
			-- The widest and tallest picture read, in pixels.

feature {NONE} -- Implementation

	told (a_words: READABLE_STRING_32)
			-- "onPicture|request|good".
		local
			l_first, l_second, l_request: INTEGER
			l_number: READABLE_STRING_32
		do
			l_first := a_words.index_of ('|', 1)
			l_second := a_words.index_of ('|', l_first + 1)
			if 0 < l_first and l_first < l_second then
				l_number := a_words.substring (l_first + 1, l_second - 1)
				if l_number.is_integer then
					l_request := l_number.to_integer
					if attached waiting.item (l_request) as al_waiting then
						waiting.remove (l_request)
						if a_words.substring (l_second + 1, a_words.count).same_string ({STRING_32} "1") then
							al_waiting.action.call ([al_waiting.memory])
						else
							al_waiting.action.call ([default_pointer])
						end
						c_give_back (al_waiting.memory)
					end
				end
			end
		end

	waiting: HASH_TABLE [TUPLE [memory: POINTER; action: PROCEDURE [TUPLE [pixels: POINTER]]], INTEGER]
			-- Each request's memory and what to tell, by request number.

	last_request: INTEGER

	Pictures_class: STRING_32 = "io.github.simple_eiffel.eifphone.EifPhonePictures"

	c_memory (a_bytes: INTEGER): POINTER
			-- `a_bytes' of memory; null when there is none.
		external
			"C inline use <stdlib.h>"
		alias
			"return malloc((size_t) $a_bytes);"
		end

	c_address (a_memory: POINTER): INTEGER_64
			-- Where `a_memory' is, as a number.
		external
			"C inline use <stdint.h>"
		alias
			"return (EIF_INTEGER_64) (intptr_t) $a_memory;"
		end

	c_give_back (a_memory: POINTER)
		external
			"C inline use <stdlib.h>"
		alias
			"free($a_memory);"
		end

end
