note
	description: "[
		The phone's motion sensors for a walk: each step, which way the phone faces
		(by the compass, and by the gyroscope alone), and the air pressure (floors are
		about 0.4 hectopascals apart); and keeping the app running, GPS and all, with
		the screen off while they are needed (a foreground service with a notice).

		`ask_permission' first (the step detector needs the user's yes), then `start';
		readings arrive through `on_reading' as (kind, detail):
		  "step"     the step's time, milliseconds on the boot clock
		  "heading"  time|degrees from north|accuracy 0-3|quaternion x|y|z|w
		  "game"     time|degrees from where it started|quaternion x|y|z|w
		  "pressure" time|hectopascals
		and "granted", "denied", "has" (what `ask_what' found), "kept", "failed"; of
		`rest_until_moved' "resting" or "restless", "moved", "looked"; and "ended".
		Needs sensors = true in eifphone.toml.
	]"
	author: "Larry Rix"

class
	PHONE_SENSORS

inherit
	PHONE_CONTROL

create
	make

feature {NONE} -- Initialization

	make (a_controls: PHONE_CONTROLS)
		do
			make_control (a_controls, Control_any, Sensors_class)
			listen ("setOnSensorsListener", agent heard)
		ensure
			mine: controls = a_controls
		end

feature -- Access

	on_reading: detachable PROCEDURE [TUPLE [kind: READABLE_STRING_32; detail: READABLE_STRING_32]]
			-- Told each reading and answer (see the class's note).

feature -- Element change

	set_on_reading (a_action: PROCEDURE [TUPLE [kind: READABLE_STRING_32; detail: READABLE_STRING_32]])
		do
			on_reading := a_action
		ensure
			set: on_reading = a_action
		end

feature -- Basic operations

	ask_permission
			-- Ask for the step detector and the notice; told "granted" or "denied".
		do
			call ("askPermission")
		end

	ask_what
			-- Ask which sensors the phone has; told "has" with some of: step heading game pressure.
		do
			call ("askWhat")
		end

	rest_until_moved (a_look_ms: INTEGER)
			-- While kept running: let the phone sleep until it is carried or driven off. Told
			-- "resting", or "restless" if this phone cannot (it is kept awake as before); then
			-- "moved", awake again, and `a_look_ms' later "looked": time to rest again if the
			-- moving was nothing. `keep_running' ends the rest. Stop the GPS too: it is not
			-- touched here.
		require
			a_while: a_look_ms >= 1000
		do
			call_integer ("restUntilMoved", a_look_ms)
		end

	ask_last_end
			-- Ask why the app last ended; told "ended" with reason|milliseconds since 1970|
			-- Android's words, the reason one of: user itself crash stuck memory resources signal
			-- updated, or "other" and a number; empty if not known (before Android 11).
		do
			call ("askLastEnd")
		end

	start
			-- Start the readings.
		do
			call ("start")
		end

	stop
			-- Stop them.
		do
			call ("stop")
		end

	start_steps
			-- Start telling the steps only, which takes next to no power; `start' and `stop' leave them on.
		do
			call ("startSteps")
		end

	stop_steps
			-- Stop telling them, unless `start' has all readings on.
		do
			call ("stopSteps")
		end

	keep_running (a_note: READABLE_STRING_32)
			-- Keep the app running with the screen off, `a_note' in the notice. The phone is held
			-- awake for at most four hours: called again, they start anew. It ends with the app.
		do
			call_text ("keepRunning", a_note)
		end

	let_go
			-- Let the app be frozen out of sight again.
		do
			call ("letGo")
		end

feature {NONE} -- Implementation

	heard (a_words: READABLE_STRING_32)
			-- "onSensors|kind|detail".
		local
			l_first, l_second: INTEGER
		do
			l_first := a_words.index_of ('|', 1)
			l_second := a_words.index_of ('|', l_first + 1)
			if l_first > 0 and l_second > 0 and then attached on_reading as al_action then
				al_action.call ([a_words.substring (l_first + 1, l_second - 1), a_words.substring (l_second + 1, a_words.count)])
			end
		end

	Sensors_class: STRING_32 = "io.github.simple_eiffel.eifphone.EifPhoneSensors"

end
