note
	description: "[
		Replaces the app with a newer package of itself, for an app that no store updates.
		Needs `updates = true' under [android] in eifphone.toml. Make one and keep it.

			create updater.make (phone.controls)
			updater.set_on_told (agent on_update)
			updater.ask_allowed
			updater.install (path, sha256)

		The action hears a word and its detail:
			"allowed"		the app may install packages
			"blocked"		it may not: `open_permission' shows the phone's switch for it
			"asking"		the phone asks the user to confirm
			"installing"	handed over; Android closes the app when it goes through
			"failed"		nothing was changed, and the detail says why: "checksum", "not newer",
							"another app", "not a package", "no file", "canceled", or Android's words

		Only a newer package of this same app is handed over, and only if its bytes have the
		checksum given; Android itself refuses one signed with another key. The app's files stay.
		Afterward a notice offers to open the new version, since an app may not open itself.
		Save everything before `install'.
	]"
	author: "Larry Rix"

class
	PHONE_UPDATER

inherit
	PHONE_CONTROL

create
	make

feature {NONE} -- Initialization

	make (a_controls: PHONE_CONTROLS)
		do
			make_control (a_controls, Control_any, Updater_class)
			listen ("setOnUpdateListener", agent told)
		ensure
			mine: controls = a_controls
		end

feature -- Status

	is_sha256 (a_text: READABLE_STRING_8): BOOLEAN
			-- Is `a_text' 64 hexadecimal digits?
		do
			Result := a_text.count = 64 and then across a_text as ic all ic.is_hexa_digit end
		end

	is_path (a_path: READABLE_STRING_32): BOOLEAN
			-- Can `a_path' be sent as a file's place?
		do
			Result := not a_path.is_empty and not a_path.has ('%N') and not a_path.has ('%U')
		end

feature -- Commands

	set_on_told (a_action: PROCEDURE [TUPLE [word, detail: READABLE_STRING_32]])
			-- What hears how it goes.
		do
			on_told := a_action
		end

	ask_allowed
			-- May the app install packages? Answered "allowed" or "blocked".
		do
			call ("askAllowed")
		end

	open_permission
			-- Show the phone's page with this app's switch for installing packages.
		do
			call ("openPermission")
		end

	install (a_path: READABLE_STRING_32; a_sha256: READABLE_STRING_8)
			-- Replace the app with the package in the file `a_path', whose checksum is `a_sha256'.
		require
			path_valid: is_path (a_path)
			checksum_valid: is_sha256 (a_sha256)
		do
				-- Looked at here too: a lean build has no preconditions.
			if is_path (a_path) and is_sha256 (a_sha256) then
				call_text ("install", a_sha256.to_string_32 + {STRING_32} "%N" + a_path.to_string_32)
			elseif attached on_told as al_action then
				al_action.call ([{STRING_32} "failed", {STRING_32} "checksum"])
			end
		end

feature {NONE} -- Implementation

	told (a_words: READABLE_STRING_32)
			-- "onUpdate|word|detail"; the detail may hold more '|'.
		local
			l_first, l_second: INTEGER
		do
			l_first := a_words.index_of ('|', 1)
			l_second := a_words.index_of ('|', l_first + 1)
			if 0 < l_first and l_first < l_second and then attached on_told as al_action then
				al_action.call ([a_words.substring (l_first + 1, l_second - 1), a_words.substring (l_second + 1, a_words.count)])
			end
		end

	on_told: detachable PROCEDURE [TUPLE [word, detail: READABLE_STRING_32]]

	Updater_class: STRING_32 = "io.github.simple_eiffel.eifphone.EifPhoneUpdater"

end
