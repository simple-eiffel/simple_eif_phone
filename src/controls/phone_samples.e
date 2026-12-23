note
	description: "[
		Short recorded sounds from the app's "assets" folder (an .ogg or .wav of a few
		seconds) that may ring over one another, unlike PHONE_TONES's patterns, which
		queue. Each is played panned, at a loudness, faster (and so higher) or slower,
		and after a delay. They play on the navigation-guidance stream, and other audio
		ducks while they sound. Load each once, a moment before its first use.

			create samples.make (phone.controls)
			samples.load ("ping", "sonar_ping.ogg")
			samples.play ("ping", 60, 80, 100, 0)      -- toward the right
			samples.play ("ping", 60, 30, 100, 400)    -- its faint return, 0.4 seconds after
			samples.soften                             -- a voice is about to speak
	]"
	author: "Larry Rix"

class
	PHONE_SAMPLES

inherit
	PHONE_CONTROL

create
	make

feature {NONE} -- Initialization

	make (a_controls: PHONE_CONTROLS)
		do
			make_control (a_controls, Control_any, Samples_class)
		ensure
			mine: controls = a_controls
		end

feature -- Basic operations

	load (a_name, a_asset: READABLE_STRING_8)
			-- Read the sound at `a_asset' (its path under "assets") to be played as `a_name'.
		require
			named: not a_name.is_empty and not a_name.has ('|')
			a_path: not a_asset.is_empty and not a_asset.has ('|')
		do
			call_text ("load", (a_name.to_string_8 + "|" + a_asset.to_string_8).to_string_32)
		end

	play (a_name: READABLE_STRING_8; a_pan, a_loudness, a_rate, a_delay: INTEGER)
			-- Sound `a_name' after `a_delay' milliseconds, from all left (-100) to all right
			-- (100), at `a_loudness' (1 to 100) and `a_rate' percent of its speed and pitch.
		require
			named: not a_name.is_empty and not a_name.has ('|')
			pan_valid: -100 <= a_pan and a_pan <= 100
			loudness_valid: 1 <= a_loudness and a_loudness <= 100
			rate_valid: 50 <= a_rate and a_rate <= 200
			delay_valid: a_delay >= 0
		do
			call_text ("play", (a_name.to_string_8 + "|" + a_pan.out + "|" + a_loudness.out + "|" + a_rate.out + "|" + a_delay.out).to_string_32)
		end

	soften
			-- Drop what still rings to a fifth, and do not start what is waiting.
		do
			call_text ("soften", {STRING_32} "")
		end

feature {NONE} -- Implementation

	Samples_class: STRING_32 = "io.github.simple_eiffel.eifphone.EifPhoneSamples"

end
