note
	description: "[
		A small panel of the app's own that floats over whatever app is in front: a line of text
		with a running clock, and buttons. The user drags it by its line, and it stays where it
		was put. Nothing of the app below is read, and touches outside the panel go to that app.
		Needs "android.permission.SYSTEM_ALERT_WINDOW" among the permissions in eifphone.toml,
		and the user's yes: `ask_allowed', and if "blocked", `open_permission'. For an app that is
		not from a store, Android 15 may keep that switch gray until the user lifts the
		restriction on the app's own page (`open_app_page'). Make one and keep it; the app must
		keep running while another is in front (PHONE_SENSORS.keep_running) to hear the buttons.

			create overlay.make (phone.controls)
			overlay.set_on_told (agent on_overlay)
			overlay.set_words ("At the store")
			overlay.set_clock (since_ms)
			overlay.clear_buttons
			overlay.add_button ("go", "Got it", 0xFF1A73E8)
			overlay.show

		The action hears a word and its detail: "allowed", "blocked", "shown", "hidden", "failed"
		(and why), "tap" (and the button's code), "text" (the line was tapped).
	]"
	author: "Larry Rix"

class
	PHONE_OVERLAY

inherit
	PHONE_CONTROL

create
	make

feature {NONE} -- Initialization

	make (a_controls: PHONE_CONTROLS)
		do
			create buttons.make_empty
			make_control (a_controls, Control_any, Overlay_class)
			listen ("setOnOverlayListener", agent told)
		ensure
			mine: controls = a_controls
		end

feature -- Status

	is_shown: BOOLEAN
			-- Did the phone say the panel is shown?

	is_code (a_code: READABLE_STRING_8): BOOLEAN
			-- Can `a_code' name a button?
		do
			Result := not a_code.is_empty and then not (a_code.has ('|') or a_code.has ('%N'))
		end

	is_label (a_label: READABLE_STRING_32): BOOLEAN
			-- Can `a_label' be on a button?
		do
			Result := not a_label.is_empty and then not a_label.has ('%N')
		end

feature -- Commands

	set_on_told (a_action: PROCEDURE [TUPLE [word, detail: READABLE_STRING_32]])
			-- What hears the taps and answers.
		do
			on_told := a_action
		end

	ask_allowed
			-- May the app show the panel? Answered "allowed" or "blocked".
		do
			call ("askAllowed")
		end

	open_permission
			-- Show the phone's page with the switch for it.
		do
			call ("openPermission")
		end

	open_app_page
			-- Show the app's own page in the phone's settings.
		do
			call ("openAppPage")
		end

	set_words (a_words: READABLE_STRING_32)
			-- The line.
		do
			call_text ("setWords", a_words)
		end

	set_clock (a_from_ms: INTEGER_64)
			-- After the words, count up from `a_from_ms' (milliseconds since 1970); 0: no clock.
			-- The phone runs it by itself.
		require
			not_negative: a_from_ms >= 0
		do
			call_text ("setClock", a_from_ms.out.to_string_32)
		end

	clear_buttons
			-- Begin a new set; nothing changes on the screen before `show_buttons'.
		do
			create buttons.make_empty
		end

	add_button (a_code: READABLE_STRING_8; a_label: READABLE_STRING_32; a_color: NATURAL_32)
			-- One more, `a_label' on `a_color' (0xAARRGGBB); as many go in a row as fit. A code or label
			-- that cannot be sent is left out.
		require
			code_valid: is_code (a_code)
			label_valid: is_label (a_label)
		do
				-- Looked at here too: a lean build has no preconditions.
			if is_code (a_code) and is_label (a_label) then
				if not buttons.is_empty then
					buttons.append_character ('%N')
				end
				buttons.append (a_code.to_string_32)
				buttons.append ({STRING_32} "|#")
				buttons.append (a_color.to_hex_string.to_string_32)
				buttons.append_character ('|')
				buttons.append (a_label)
			end
		end

	show_buttons
			-- Put the set on the panel.
		do
			call_text ("setButtons", buttons)
		end

	show
			-- Show the panel; told "shown", or "failed" and why.
		do
			show_buttons
			call ("showPanel")
		end

	hide
			-- Take it away; told "hidden".
		do
			call ("hidePanel")
		end

	open_app
			-- Bring the app to the front.
		do
			call ("openApp")
		end

feature {NONE} -- Implementation

	buttons: STRING_32
			-- The set as it goes out: code|color|label, a line each.

	told (a_words: READABLE_STRING_32)
			-- "onOverlay|word|detail".
		local
			l_first, l_second: INTEGER
			l_word: READABLE_STRING_32
		do
			l_first := a_words.index_of ('|', 1)
			l_second := a_words.index_of ('|', l_first + 1)
			if 0 < l_first and l_first < l_second then
				l_word := a_words.substring (l_first + 1, l_second - 1)
				if l_word.same_string ({STRING_32} "shown") then
					is_shown := True
				elseif l_word.same_string ({STRING_32} "hidden") or l_word.same_string ({STRING_32} "failed") then
					is_shown := False
				end
				if attached on_told as al_action then
					al_action.call ([l_word, a_words.substring (l_second + 1, a_words.count)])
				end
			end
		end

	on_told: detachable PROCEDURE [TUPLE [word, detail: READABLE_STRING_32]]

	Overlay_class: STRING_32 = "io.github.simple_eiffel.eifphone.EifPhoneOverlay"

end
