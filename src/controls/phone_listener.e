note
	description: "[
		Turns what the person says into text, with the phone's own recognizer: the sound
		never leaves the phone, and no internet is needed. Android 12 or later.
		Needs `listening = true' under [android] in eifphone.toml. Make one and keep it.

			create listener.make (phone.controls)
			listener.ask_permission (agent on_answer)
			listener.start ("en-US", agent on_heard)
			listener.stop

		The action hears a state and its detail:
			"listening"	the microphone is on
			"partial"	the likeliest reading so far
			"heard"		the final readings, the likeliest first, a '|' between them
			"stopped"	`stop' ended it
			"failed"	"silence", "permission", "language" (Android is asked to fetch it),
						"none" (no such recognizer on this phone) or "error" and its number

		`start' hears one utterance. `start_long' listens through pauses, for dictation, until
		`finish' or a minute of silence, and tells more:
			"segment"	the final readings of a part; the listening goes on
			"level"		how loud it is, in tenths of a decibel, some 20 times a second
			"ended"		it is over, every part told
		A phone before Android 13 ends at a pause with "heard"; start again to go on.
	]"
	author: "Larry Rix"

class
	PHONE_LISTENER

inherit
	PHONE_CONTROL

create
	make

feature {NONE} -- Initialization

	make (a_controls: PHONE_CONTROLS)
			-- A listener, not yet listening.
		do
			make_control (a_controls, Control_any, Listener_class)
			listen ("setOnListenListener", agent told)
		ensure
			mine: controls = a_controls
			quiet: not is_listening
		end

feature -- Status

	is_listening: BOOLEAN
			-- Has `start' been called, with no end to it yet?

feature -- Commands

	ask_permission (a_action: PROCEDURE [TUPLE [granted: BOOLEAN]])
			-- Ask the person for the microphone. `a_action' hears the answer.
		do
			permission_action := a_action
			call ("askPermission")
		end

	start (a_language: READABLE_STRING_8; a_action: PROCEDURE [TUPLE [state: READABLE_STRING_32; detail: READABLE_STRING_32]])
			-- Listen in `a_language', such as "en-US", until the person stops speaking.
		require
			language_given: not a_language.is_empty
			quiet: not is_listening
		do
			listen_action := a_action
			is_listening := True
			call_text ("start", a_language.to_string_32)
		ensure
			listening: is_listening
		end

	start_long (a_language: READABLE_STRING_8; a_action: PROCEDURE [TUPLE [state: READABLE_STRING_32; detail: READABLE_STRING_32]])
			-- Listen in `a_language' through the person's pauses, until `finish'.
		require
			language_given: not a_language.is_empty
			quiet: not is_listening
		do
			listen_action := a_action
			is_listening := True
			call_text ("startLong", a_language.to_string_32)
		ensure
			listening: is_listening
		end

	finish
			-- Take no more in; what was heard is still told, and then the end.
		do
			call ("finish")
		end

	stop
			-- Stop at once. "stopped" follows if it was listening.
		do
			call ("stop")
		end

feature {NONE} -- Implementation

	told (a_words: READABLE_STRING_32)
			-- "onListen|state|detail"; the detail may hold more '|'.
		local
			l_first, l_second: INTEGER
			l_state, l_detail: READABLE_STRING_32
		do
			l_first := a_words.index_of ('|', 1)
			l_second := a_words.index_of ('|', l_first + 1)
			if l_first > 0 and l_second > 0 then
				l_state := a_words.substring (l_first + 1, l_second - 1)
				l_detail := a_words.substring (l_second + 1, a_words.count)
				if l_state.same_string ({STRING_32} "granted") or l_state.same_string ({STRING_32} "denied") then
					if attached permission_action as al_action then
						permission_action := Void
						al_action.call ([l_state.same_string ({STRING_32} "granted")])
					end
				else
					is_listening := l_state.same_string ({STRING_32} "listening") or l_state.same_string ({STRING_32} "partial")
						or l_state.same_string ({STRING_32} "segment") or l_state.same_string ({STRING_32} "level")
					if attached listen_action as al_action then
						al_action.call ([l_state, l_detail])
					end
				end
			end
		end

	permission_action: detachable PROCEDURE [TUPLE [granted: BOOLEAN]]

	listen_action: detachable PROCEDURE [TUPLE [state: READABLE_STRING_32; detail: READABLE_STRING_32]]

	Listener_class: STRING_32 = "io.github.simple_eiffel.eifphone.EifPhoneListener"

end
