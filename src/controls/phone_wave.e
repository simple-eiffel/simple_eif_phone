note
	description: "[
		A sound wave: a bar for each loudness given, the newest at the right, running to
		the left as more come. With PHONE_LISTENER's "level" it shows a person that the
		phone hears them.

			create wave.make (phone.controls)
			wave.add_level (70)
	]"
	author: "Larry Rix"

class
	PHONE_WAVE

inherit
	PHONE_CONTROL

create
	make

feature {NONE} -- Initialization

	make (a_controls: PHONE_CONTROLS)
			-- A flat wave.
		do
			make_control (a_controls, Control_any, Wave_class)
		ensure
			mine: controls = a_controls
		end

feature -- Element change

	add_level (a_level: INTEGER)
			-- One more bar: 0 is a dot, 100 the full height.
		require
			in_range: 0 <= a_level and a_level <= 100
		do
			call_integer ("addLevel", a_level)
		end

	clear
			-- Flat again.
		do
			call ("clearLevels")
		end

	set_color (a_color: NATURAL_32)
			-- Bars in `a_color' (0xAARRGGBB).
		do
			call_integer ("setTint", a_color.as_integer_32)
		end

feature {NONE} -- Implementation

	Wave_class: STRING_32 = "io.github.simple_eiffel.eifphone.EifPhoneWave"

end
