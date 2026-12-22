note
	description: "[
		Short tones made on the phone, never a voice: an app's chimes for "a turn is
		coming", "new route", "arrived". A pattern is notes "hertz:milliseconds" split
		by commas (hertz 0 is a rest), each a soft bell: quick attack, fading tail.
		A note may say how loud it is, 1 to 100 (full when left out): "880:300:35"
		sounds at about a third, as the faint return after a ping.
		They play on the navigation-guidance stream, panned left or right, and other
		audio ducks while they sound. Patterns queue: one ends before the next starts.
		Make one and keep it.

			create tones.make (phone.controls)
			tones.play ("659:120,880:260", -60)   -- two notes, toward the left
			tones.play ("1100:400:80,1100:500:30", 60)   -- a ping, then its faint return, right
	]"
	author: "Larry Rix"

class
	PHONE_TONES

inherit
	PHONE_CONTROL

create
	make

feature {NONE} -- Initialization

	make (a_controls: PHONE_CONTROLS)
		do
			make_control (a_controls, Control_any, Tones_class)
		ensure
			mine: controls = a_controls
		end

feature -- Status report

	is_valid_pattern (a_pattern: READABLE_STRING_8): BOOLEAN
			-- Is `a_pattern' one or more "hertz:milliseconds" or "hertz:milliseconds:loudness"
			-- notes split by commas, hertz 0 (a rest) to 8000, milliseconds 1 to 5000,
			-- loudness 1 to 100?
		local
			l_notes, l_parts: LIST [STRING_8]
		do
			if not a_pattern.is_empty then
				l_notes := a_pattern.to_string_8.split (',')
				from
					Result := True
					l_notes.start
				until
					not Result or l_notes.after
				loop
					l_parts := l_notes.item.split (':')
					Result := (l_parts.count = 2 or l_parts.count = 3) and then l_parts [1].is_integer and then l_parts [2].is_integer
						and then l_parts [1].to_integer >= 0 and then l_parts [1].to_integer <= 8000
						and then l_parts [2].to_integer >= 1 and then l_parts [2].to_integer <= 5000
						and then (l_parts.count = 2 or else (l_parts [3].is_integer
							and then l_parts [3].to_integer >= 1 and then l_parts [3].to_integer <= 100))
					l_notes.forth
				end
			end
		end

feature -- Basic operations

	play (a_pattern: READABLE_STRING_8; a_pan: INTEGER)
			-- Sound `a_pattern', from all left (-100) through the middle (0) to all right (100).
		require
			valid: is_valid_pattern (a_pattern)
			pan_valid: -100 <= a_pan and a_pan <= 100
		local
			l_wire: STRING_32
		do
			create l_wire.make (a_pattern.count + 8)
			l_wire.append_integer (a_pan)
			l_wire.append_character ('|')
			l_wire.append_string_general (a_pattern)
			call_text ("play", l_wire)
		end

feature {NONE} -- Implementation

	Tones_class: STRING_32 = "io.github.simple_eiffel.eifphone.EifPhoneTones"

end
