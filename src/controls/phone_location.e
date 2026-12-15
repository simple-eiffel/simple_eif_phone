note
	description: "[
		The phone's GPS, through Android's own LocationManager (no Google Play
		services). Needs `location = true' under [android] in eifphone.toml, which
		needs `controls = true'. Make one and keep it.

			create gps.make (phone.controls)
			gps.set_on_fix (agent on_fix)
			gps.ask_permission (agent on_answer)   -- then, if granted:
			gps.start (1000)

		Fixes come while the app is on screen. Call `stop' when they are no longer
		needed: GPS costs battery. `set_on_state' hears "started", "off" (the person
		turned location off), "on", "denied" and "failed", with detail.
	]"
	author: "Larry Rix"

class
	PHONE_LOCATION

inherit
	PHONE_CONTROL

	PHONE_FIX_WIRE

create
	make

feature {NONE} -- Initialization

	make (a_controls: PHONE_CONTROLS)
			-- GPS, not yet started.
		do
			create state.make_empty   -- before make_control, which hands Current out
			make_control (a_controls, Control_any, Location_class)
			listen ("setOnLocationListener", agent heard)
		ensure
			mine: controls = a_controls
			quiet: not is_started
			no_fix: last_fix = Void and fix_count = 0
		end

feature -- Access

	last_fix: detachable PHONE_FIX
			-- The newest fix, if any came.

	fix_count: INTEGER
			-- Fixes heard since `make'.

	state: STRING_32
			-- The last state Android reported, or empty.

feature -- Status

	is_started: BOOLEAN
			-- Has `start' been called since the last `stop'?

feature -- Element change

	set_on_fix (a_action: PROCEDURE [TUPLE [PHONE_FIX]])
			-- `a_action' hears each fix.
		do
			on_fix := a_action
		ensure
			set: on_fix = a_action
		end

	set_on_state (a_action: PROCEDURE [TUPLE [state: READABLE_STRING_32; detail: READABLE_STRING_32]])
			-- `a_action' hears each change of state.
		do
			on_state := a_action
		ensure
			set: on_state = a_action
		end

feature -- Commands

	ask_permission (a_action: PROCEDURE [TUPLE [granted: BOOLEAN]])
			-- Ask the person for precise location. `a_action' hears the answer.
		do
			permission_action := a_action
			call ("askPermission")
		end

	start (a_interval_ms: INTEGER)
			-- Start GPS fixes, at most one every `a_interval_ms' milliseconds.
		require
			interval_valid: a_interval_ms >= 0
		do
			call_integer ("start", a_interval_ms)
			is_started := True
		ensure
			started: is_started
		end

	stop
			-- Stop GPS fixes.
		do
			call ("stop")
			is_started := False
		ensure
			stopped: not is_started
		end

feature {NONE} -- Implementation

	heard (a_words: READABLE_STRING_32)
			-- "onLocation|state|detail". A fix's detail is its fields, split by commas.
		local
			l_words, l_state, l_detail: STRING_32
			l_first, l_second: INTEGER
			l_fields: LIST [STRING_32]
			l_fix: PHONE_FIX
		do
			l_words := a_words.to_string_32
			l_first := l_words.index_of ('|', 1)
			l_second := l_words.index_of ('|', l_first + 1)
			if l_first > 0 and l_second > 0 then
				l_state := l_words.substring (l_first + 1, l_second - 1)
				l_detail := l_words.substring (l_second + 1, l_words.count)
				if l_state.same_string (State_granted) or l_state.same_string (State_denied) then
					if attached permission_action as al_action then
						permission_action := Void
						al_action.call ([l_state.same_string (State_granted)])
					end
				end
				if l_state.same_string (State_fix) then
					l_fields := l_detail.split (',')
					if is_wire (l_fields) then
						create l_fix.make_from_wire (l_fields)
						last_fix := l_fix
						fix_count := fix_count + 1
						if attached on_fix as al_action then
							al_action.call ([l_fix])
						end
					end
				elseif not l_state.same_string (State_granted) then
					state := l_state
					if attached on_state as al_action then
						al_action.call ([l_state, l_detail])
					end
				end
			end
		end

	on_fix: detachable PROCEDURE [TUPLE [PHONE_FIX]]

	on_state: detachable PROCEDURE [TUPLE [state: READABLE_STRING_32; detail: READABLE_STRING_32]]

	permission_action: detachable PROCEDURE [TUPLE [granted: BOOLEAN]]

	State_granted: STRING_32 = "granted"
	State_denied: STRING_32 = "denied"
	State_fix: STRING_32 = "fix"

	Location_class: STRING_32 = "io.github.simple_eiffel.eifphone.EifPhoneLocation"

invariant
	count_not_negative: fix_count >= 0
	fix_iff_counted: (last_fix /= Void) = (fix_count > 0)

end
