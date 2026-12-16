note
	description: "[
		Links other apps send to this one: a geo: place, the assistant's "navigate
		to", or any scheme the app lists. eifphone.toml names them under [android]:

			navigation = true                  # geo: links and the NAVIGATE action
			links = ["google.navigation"]      # more schemes, opened with VIEW

		Both need `controls = true'. Make one PHONE_LINKS and keep it.

			create links.make (phone.controls)
			links.ask_launch_link (agent on_link)   -- the link that started the app
			links.set_on_link (agent on_link)       -- links that come while it runs
	]"
	author: "Larry Rix"

class
	PHONE_LINKS

inherit
	PHONE_CONTROL

create
	make

feature {NONE} -- Initialization

	make (a_controls: PHONE_CONTROLS)
			-- Ready to hear links.
		do
			make_control (a_controls, Control_any, Links_class)
			listen ("setOnLinkListener", agent heard)
		ensure
			mine: controls = a_controls
			none_yet: link_count = 0
		end

feature -- Access

	link_count: INTEGER
			-- Links that arrived while the app ran.

feature -- Element change

	set_on_link (a_action: PROCEDURE [TUPLE [action: READABLE_STRING_32; link: READABLE_STRING_32]])
			-- `a_action' hears each link that arrives while the app runs, with
			-- Android's action, such as `Action_navigate'.
		do
			on_link := a_action
		ensure
			set: on_link = a_action
		end

feature -- Commands

	ask_launch_link (a_action: PROCEDURE [TUPLE [action: READABLE_STRING_32; link: READABLE_STRING_32]])
			-- `a_action' hears the action and link the app was started with: both
			-- empty when it was started from its icon.
		do
			ask ("launchLink", agent launch_answered (?, a_action))
		end

feature -- Constants

	Action_navigate: STRING_32 = "android.intent.action.NAVIGATE"
			-- What Gemini and the Google Assistant send to start driving.

	Action_view: STRING_32 = "android.intent.action.VIEW"
			-- What a geo: link from another app uses.

feature {NONE} -- Implementation

	launch_answered (a_answer: READABLE_STRING_32; a_action: PROCEDURE [TUPLE [action: READABLE_STRING_32; link: READABLE_STRING_32]])
			-- `a_answer' is the action, the mark, then the link; or empty.
		local
			i: INTEGER
		do
			i := a_answer.index_of (Link_mark, 1)
			if i > 0 then
				a_action.call ([a_answer.substring (1, i - 1), a_answer.substring (i + 1, a_answer.count)])
			else
				a_action.call ([{STRING_32} "", {STRING_32} ""])
			end
		end

	heard (a_words: READABLE_STRING_32)
			-- "onLink|action|link". The link may hold | itself; the action never does.
		local
			l_first, l_second: INTEGER
		do
			l_first := a_words.index_of ('|', 1)
			l_second := a_words.index_of ('|', l_first + 1)
			if l_first > 0 and l_second > 0 then
				link_count := link_count + 1
				if attached on_link as al_action then
					al_action.call ([a_words.substring (l_first + 1, l_second - 1), a_words.substring (l_second + 1, a_words.count)])
				end
			end
		end

	on_link: detachable PROCEDURE [TUPLE [action: READABLE_STRING_32; link: READABLE_STRING_32]]

	Link_mark: CHARACTER_32 = '%/0x1D/'
			-- Between the action and the link in `launchLink''s answer.

	Links_class: STRING_32 = "io.github.simple_eiffel.eifphone.EifPhoneLinks"

invariant
	count_not_negative: link_count >= 0

end
