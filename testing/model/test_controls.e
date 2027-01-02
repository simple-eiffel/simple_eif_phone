note
	description: "[
		Tests for the controls cluster: the orders each control sends, and what
		each does with Android's events. Runs on a PC against a recording port.
		Real controls are tested on the emulator by examples/controls_demo.
	]"
	testing: "covers"

class
	TEST_CONTROLS

inherit
	TEST_SET_BASE

	PHONE_CONTROL_CODES
		undefine
			default_create
		end

	PHONE_EVENT_KIND
		undefine
			default_create
		end

feature -- Building

	test_ids_and_orders
			-- Each control gets its own id, and a box tells C about its children.
		local
			l_port: TEST_CONTROL_PORT
			l_controls: PHONE_CONTROLS
			l_column: PHONE_COLUMN
			l_label: PHONE_LABEL
		do
			create l_port.make
			create l_controls.make (l_port)
			create l_column.make (l_controls)
			create l_label.make (l_controls, {STRING_32} "hello")
			l_column.extend (l_label)
			l_controls.show (l_column)
			assert ("ids differ", l_column.id /= l_label.id)
			assert ("two made", l_port.count_of (Op_new) = 2 and l_controls.count = 2)
			assert ("label text sent", attached l_port.last_of (Op_text) as al_o and then al_o.text.same_string ({STRING_32} "hello"))
			assert ("child added", attached l_port.last_of (Op_add) as al_o and then al_o.id = l_column.id and then al_o.first = l_label.id)
			assert ("shown", l_controls.root = l_column and l_port.count_of (Op_show) = 1)
		end

	test_growing_share
		local
			l_port: TEST_CONTROL_PORT
			l_controls: PHONE_CONTROLS
			l_row: PHONE_ROW
			l_label: PHONE_LABEL
		do
			create l_port.make
			create l_controls.make (l_port)
			create l_row.make (l_controls)
			create l_label.make (l_controls, {STRING_32} "x")
			l_row.extend_growing (l_label, 2)
			assert ("share in hundredths", attached l_port.last_of (Op_add) as al_o and then al_o.second = 200)
			l_row.remove (l_label)
			assert ("removed", l_row.children.is_empty and l_port.count_of (Op_remove) = 1)
		end

feature -- Events

	test_button_click
		local
			l_port: TEST_CONTROL_PORT
			l_controls: PHONE_CONTROLS
			l_button: PHONE_BUTTON
		do
			create l_port.make
			create l_controls.make (l_port)
			create l_button.make (l_controls, {STRING_32} "Go", agent count_up)
			hits := 0
			l_controls.dispatch (event (Kind_control_clicked, l_button.id, 0, ""))
			assert ("clicked once", hits = 1)
		end

	test_event_for_nobody_is_ignored
		local
			l_port: TEST_CONTROL_PORT
			l_controls: PHONE_CONTROLS
		do
			create l_port.make
			create l_controls.make (l_port)
			l_controls.dispatch (event (Kind_control_clicked, 999, 0, ""))
			l_controls.dispatch (create {PHONE_EVENT}.make_lifecycle (Kind_resumed, 1))
			assert ("nothing happened", l_controls.count = 0)
		end

	test_text_box_follows_typing
		local
			l_port: TEST_CONTROL_PORT
			l_controls: PHONE_CONTROLS
			l_box: PHONE_TEXT_BOX
		do
			create l_port.make
			create l_controls.make (l_port)
			create l_box.make_single_line (l_controls)
			l_box.set_on_change (agent count_up)
			hits := 0
			l_controls.dispatch (event (Kind_control_changed, l_box.id, 0, "abc"))
			assert ("text taken", l_box.text.same_string ({STRING_32} "abc"))
			assert ("told once", hits = 1)
			l_controls.dispatch (event (Kind_control_changed, l_box.id, 0, "abc"))
			assert ("the same text is no change", hits = 1)
			l_box.set_text ({STRING_32} "set by Eiffel")
			assert ("no echo", hits = 1)
		end

	test_toggle_and_slider
		local
			l_port: TEST_CONTROL_PORT
			l_controls: PHONE_CONTROLS
			l_check: PHONE_CHECK_BOX
			l_slider: PHONE_SLIDER
		do
			create l_port.make
			create l_controls.make (l_port)
			create l_check.make (l_controls, {STRING_32} "c")
			create l_slider.make (l_controls, 10)
			l_controls.dispatch (event (Kind_control_changed, l_check.id, 1, ""))
			assert ("on", l_check.is_on)
			l_controls.dispatch (event (Kind_control_changed, l_slider.id, 7, ""))
			assert ("seven", l_slider.value = 7)
			l_controls.dispatch (event (Kind_control_changed, l_slider.id, 99, ""))
			assert ("held to the maximum", l_slider.value = 10)
		end

	test_choice_ignores_android_opening_report
			-- Android reports the option a Spinner starts on; that is not a choice.
		local
			l_port: TEST_CONTROL_PORT
			l_controls: PHONE_CONTROLS
			l_choice: PHONE_CHOICE
		do
			create l_port.make
			create l_controls.make (l_port)
			create l_choice.make (l_controls)
			l_choice.add_option ({STRING_32} "a")
			l_choice.add_option ({STRING_32} "b")
			l_choice.set_on_change (agent note_index)
			last_index := 0
			l_controls.dispatch (event (Kind_control_changed, l_choice.id, 1, ""))
			assert ("no report", last_index = 0)
			l_controls.dispatch (event (Kind_control_changed, l_choice.id, 2, ""))
			assert ("real choice", last_index = 2 and l_choice.selected_index = 2)
			l_controls.dispatch (event (Kind_control_changed, l_choice.id, 9, ""))
			assert ("outside the options", l_choice.selected_index = 2)
		end

	test_radio_group
		local
			l_port: TEST_CONTROL_PORT
			l_controls: PHONE_CONTROLS
			l_radio: PHONE_RADIO_GROUP
		do
			create l_port.make
			create l_controls.make (l_port)
			create l_radio.make (l_controls)
			l_radio.add_option ({STRING_32} "a")
			l_radio.add_option ({STRING_32} "b")
			assert ("each option sent", l_port.count_of (Op_radio_add) = 2)
			l_controls.dispatch (event (Kind_control_changed, l_radio.id, 2, ""))
			assert ("chosen", l_radio.selected_index = 2)
			l_controls.dispatch (event (Kind_control_changed, l_radio.id, -1, ""))
			assert ("Android's cleared code changes nothing", l_radio.selected_index = 2)
		end

feature -- Lists

	test_list_sends_a_block
		local
			l_port: TEST_CONTROL_PORT
			l_controls: PHONE_CONTROLS
			l_list: PHONE_LIST
		do
			create l_port.make
			create l_controls.make (l_port)
			create l_list.make (l_controls)
			l_list.set_row_text (agent row_text)
			l_list.set_row_count (31000)
			assert ("no rows yet", l_port.count_of (Op_row) = 0)
			l_controls.dispatch (event (Kind_control_rows, l_list.id, 64, ""))
			assert ("one block", l_port.count_of (Op_row) = Row_block)
			assert ("told it is done", l_port.count_of (Op_rows_done) = 1)
			assert ("rows count from one", attached l_port.last_of (Op_row) as al_o and then al_o.first = 127 and then al_o.text.same_string ({STRING_32} "128"))
		end

	test_list_last_block_is_short
		local
			l_port: TEST_CONTROL_PORT
			l_controls: PHONE_CONTROLS
			l_list: PHONE_LIST
		do
			create l_port.make
			create l_controls.make (l_port)
			create l_list.make (l_controls)
			l_list.set_row_text (agent row_text)
			l_list.set_row_count (70)
			l_controls.dispatch (event (Kind_control_rows, l_list.id, 64, ""))
			assert ("six rows", l_port.count_of (Op_row) = 6)
		end

	test_list_selection
		local
			l_port: TEST_CONTROL_PORT
			l_controls: PHONE_CONTROLS
			l_list: PHONE_LIST
		do
			create l_port.make
			create l_controls.make (l_port)
			create l_list.make (l_controls)
			l_list.set_row_count (5)
			l_list.set_on_select (agent note_index)
			l_controls.dispatch (event (Kind_control_selected, l_list.id, 3, ""))
			assert ("selected", l_list.selected_index = 3 and last_index = 3)
			l_controls.dispatch (event (Kind_control_selected, l_list.id, 6, ""))
			assert ("past the end", l_list.selected_index = 3)
			l_list.set_row_count (2)
			assert ("new rows, no selection", l_list.selected_index = 0)
		end

feature -- Canvas

	test_canvas_paints_when_ready
		local
			l_port: TEST_CONTROL_PORT
			l_controls: PHONE_CONTROLS
			l_canvas: PHONE_CANVAS
		do
			create l_port.make
			create l_controls.make (l_port)
			create l_canvas.make (l_controls)
			l_canvas.set_on_paint (agent note_paint)
			l_canvas.repaint
			assert ("not before it is ready", l_port.frames = 0)
			l_controls.dispatch (control_event (Kind_control_canvas_ready, l_canvas.id, 800, 1200))
			assert ("painted", l_port.frames = 1 and not l_port.is_drawing)
			assert ("size in density-independent pixels", last_width = 400 and last_height = 600)
			l_controls.dispatch (event (Kind_control_canvas_lost, l_canvas.id, 0, ""))
			l_canvas.repaint
			assert ("not after it is lost", l_port.frames = 1)
		end

	test_canvas_finger
		local
			l_port: TEST_CONTROL_PORT
			l_controls: PHONE_CONTROLS
			l_canvas: PHONE_CANVAS
		do
			create l_port.make
			create l_controls.make (l_port)
			create l_canvas.make (l_controls)
			l_canvas.set_on_sweep (agent note_finger)
			l_controls.dispatch (control_event (Kind_control_swept, l_canvas.id, 100, 61))
			assert ("scaled", last_x = 50.0 and last_y = 30.5)
		end

	test_surface_pinch
			-- A pinch reaches `on_pinch' as a factor, and one-finger moves still arrive.
			-- (PHONE_GL_VIEW shares this through PHONE_SURFACE_CONTROL; its EGL C keeps it
			-- out of the model tests.)
		local
			l_port: TEST_CONTROL_PORT
			l_controls: PHONE_CONTROLS
			l_canvas: PHONE_CANVAS
		do
			create l_port.make
			create l_controls.make (l_port)
			create l_canvas.make (l_controls)
			l_canvas.set_on_pinch (agent note_pinch)
			l_controls.dispatch (control_event (Kind_control_pinched, l_canvas.id, 12_500, 0))
			assert ("spread", last_pinch = 1.25)
			l_controls.dispatch (control_event (Kind_control_pinched, l_canvas.id, 8_000, 0))
			assert ("closed", last_pinch = 0.8)
			l_canvas.set_on_sweep (agent note_finger)
			l_controls.dispatch (control_event (Kind_control_swept, l_canvas.id, 40, 20))
			assert ("finger", last_x = 20.0 and last_y = 10.0)
		end

	test_repaint_requests_collapse
			-- However many ask while events wait, one frame is drawn.
		local
			l_port: TEST_CONTROL_PORT
			l_controls: PHONE_CONTROLS
			l_canvas: PHONE_CANVAS
		do
			create l_port.make
			create l_controls.make (l_port)
			create l_canvas.make (l_controls)
			l_canvas.set_on_paint (agent note_paint)
			l_controls.dispatch (control_event (Kind_control_canvas_ready, l_canvas.id, 800, 1200))
			l_canvas.request_repaint
			l_canvas.request_repaint
			l_canvas.request_repaint
			assert ("nothing drawn yet", l_port.frames = 1)
			l_controls.repaint_waiting
			assert ("one frame", l_port.frames = 2 and not l_canvas.is_repaint_waiting)
			l_controls.repaint_waiting
			assert ("nothing left waiting", l_port.frames = 2)
		end

feature -- Questions and the general route

	test_confirm_answers_once
		local
			l_port: TEST_CONTROL_PORT
			l_controls: PHONE_CONTROLS
			l_id: INTEGER
		do
			create l_port.make
			create l_controls.make (l_port)
			l_controls.confirm ({STRING_32} "t", {STRING_32} "m", {STRING_32} "Yes", {STRING_32} "No", agent note_answer)
			assert ("sent", attached l_port.last_of (Op_dialog) as al_o and then al_o.text.occurrences (Field_mark) = 3)
			if attached l_port.last_of (Op_dialog) as al_o then
				l_id := al_o.id
			end
			hits := 0
			l_controls.dispatch (event (Kind_control_answered, l_id, 1, ""))
			assert ("yes", hits = 1 and last_answer)
			l_controls.dispatch (event (Kind_control_answered, l_id, 1, ""))
			assert ("only once", hits = 1)
		end

	test_general_route
		local
			l_port: TEST_CONTROL_PORT
			l_controls: PHONE_CONTROLS
			l_any: PHONE_CONTROL
		do
			create l_port.make
			create l_controls.make (l_port)
			create l_any.make_any (l_controls, "android.widget.RatingBar")
			assert ("class sent", attached l_port.last_of (Op_new) as al_o and then al_o.first = Control_any and then al_o.text.same_string ({STRING_32} "android.widget.RatingBar"))
			l_any.call_integer ("setNumStars", 5)
			assert ("number sent", attached l_port.last_of (Op_call) as al_o and then al_o.first = 5 and then al_o.second = Argument_integer)
			l_any.ask ("getRating", agent note_text)
			assert ("asked", attached l_port.last_of (Op_ask) as al_o and then al_o.first = 1)
			l_controls.dispatch (event (Kind_control_answered, l_any.id, 1, "3.5"))
			assert ("answered", last_text.same_string ({STRING_32} "3.5"))
			l_any.listen ("setOnRatingBarChangeListener", agent note_text)
			l_controls.dispatch (event (Kind_control_called, l_any.id, 0, "onRatingChanged|4.0|true"))
			assert ("heard", last_text.same_string ({STRING_32} "onRatingChanged|4.0|true"))
			l_controls.dispatch (event (Kind_control_failed, l_any.id, 0, "setNope: no such method"))
			assert ("failure kept", attached l_any.last_failure as al_f and then al_f.has_substring ("setNope"))
		end

feature -- Navigation

	test_fix_wire
			-- Seven fields make a fix; empty ones are values Android lacked.
		local
			l_fix: PHONE_FIX
			l_wire: PHONE_FIX_WIRE
		do
			create l_wire
			assert ("full", l_wire.is_wire (({STRING_32} "33.7489954,-84.3879824,320.5,13.41,271.0,4.0,1765800000000").split (',')))
			assert ("sparse", l_wire.is_wire (({STRING_32} "33.7489954,-84.3879824,,,,,1765800000000").split (',')))
			assert ("six refused", not l_wire.is_wire (({STRING_32} "33.7,-84.3,,,,").split (',')))
			assert ("eight: with the boot clock", l_wire.is_wire (({STRING_32} "33.7,-84.3,,,,,1765800000000,123456").split (',')))
			assert ("eight: boot clock whole", not l_wire.is_wire (({STRING_32} "33.7,-84.3,,,,,1765800000000,1.5").split (',')))
			create l_fix.make_from_wire (({STRING_32} "33.7,-84.3,,,,,1765800000000,123456").split (','))
			assert ("boot clock kept", l_fix.has_elapsed and l_fix.elapsed_ms = 123456)
			assert ("latitude range", not l_wire.is_wire (({STRING_32} "91.0,-84.3,,,,,1").split (',')))
			assert ("longitude range", not l_wire.is_wire (({STRING_32} "33.7,-181.0,,,,,1").split (',')))
			assert ("time whole", not l_wire.is_wire (({STRING_32} "33.7,-84.3,,,,,1.5").split (',')))
			assert ("speed a number", not l_wire.is_wire (({STRING_32} "33.7,-84.3,,fast,,,1").split (',')))
			create l_fix.make_from_wire (({STRING_32} "33.7489954,-84.3879824,320.5,13.41,271.0,4.0,1765800000000").split (','))
			assert ("latitude", (l_fix.latitude - 33.7489954).abs < 1.0e-9)
			assert ("longitude", (l_fix.longitude + 84.3879824).abs < 1.0e-9)
			assert ("all there", l_fix.has_altitude and l_fix.has_speed and l_fix.has_bearing and l_fix.has_accuracy)
			assert ("30 miles per hour", (l_fix.speed_in_miles_per_hour - 29.997).abs < 0.01)
			assert ("time", l_fix.time = 1765800000000)
			create l_fix.make_from_wire (({STRING_32} "33.7489954,-84.3879824,,,,,1765800000000").split (','))
			assert ("nothing else", not l_fix.has_altitude and not l_fix.has_speed and not l_fix.has_bearing and not l_fix.has_accuracy)
		end

	test_location_hears_fix_and_states
			-- PHONE_LOCATION turns the helper's words into fixes, states and the permission answer.
		local
			l_port: TEST_CONTROL_PORT
			l_controls: PHONE_CONTROLS
			l_gps: PHONE_LOCATION
		do
			create l_port.make
			create l_controls.make (l_port)
			create l_gps.make (l_controls)
			assert ("class sent", attached l_port.last_of (Op_new) as al_o and then al_o.text.same_string ({STRING_32} "io.github.simple_eiffel.eifphone.EifPhoneLocation"))
			l_gps.ask_permission (agent note_granted)
			l_controls.dispatch (event (Kind_control_called, l_gps.id, 0, "onLocation|granted|"))
			assert ("granted", last_granted)
			l_gps.set_on_state (agent note_state)
			l_gps.start (1000)
			assert ("interval sent", attached l_port.last_of (Op_call) as al_o and then al_o.first = 1000 and then al_o.second = Argument_integer)
			l_controls.dispatch (event (Kind_control_called, l_gps.id, 0, "onLocation|started|"))
			assert ("state", l_gps.state.same_string ({STRING_32} "started") and last_text.same_string ({STRING_32} "started"))
			l_controls.dispatch (event (Kind_control_called, l_gps.id, 0, "onLocation|fix|33.7489954,-84.3879824,,13.41,90.0,5.0,1765800000000"))
			assert ("one fix", l_gps.fix_count = 1)
			assert ("fix kept", attached l_gps.last_fix as al_f and then al_f.has_speed and then not al_f.has_altitude)
			l_controls.dispatch (event (Kind_control_called, l_gps.id, 0, "onLocation|fix|999,0,,,,,1"))
			assert ("bad fix dropped", l_gps.fix_count = 1)
			l_controls.dispatch (event (Kind_control_called, l_gps.id, 0, "onLocation|off|gps"))
			assert ("off heard", l_gps.state.same_string ({STRING_32} "off"))
			l_gps.stop
			assert ("stopped", not l_gps.is_started)
		end

	test_links_launch_and_arrival
			-- PHONE_LINKS splits the launch answer and the links that arrive later.
		local
			l_port: TEST_CONTROL_PORT
			l_controls: PHONE_CONTROLS
			l_links: PHONE_LINKS
		do
			create l_port.make
			create l_controls.make (l_port)
			create l_links.make (l_controls)
			l_links.ask_launch_link (agent note_link)
			l_controls.dispatch (event (Kind_control_answered, l_links.id, 1, "android.intent.action.NAVIGATE%/0x1D/geo:0,0?q=Googleplex"))
			assert ("action", last_action.same_string (l_links.Action_navigate))
			assert ("link", last_text.same_string ({STRING_32} "geo:0,0?q=Googleplex"))
			l_links.ask_launch_link (agent note_link)
			l_controls.dispatch (event (Kind_control_answered, l_links.id, 2, ""))
			assert ("icon start", last_action.is_empty and last_text.is_empty)
			l_links.set_on_link (agent note_link)
			l_controls.dispatch (event (Kind_control_called, l_links.id, 0, "onLink|android.intent.action.VIEW|geo:33.7,-84.3?q=a|b"))
			assert ("later link", last_action.same_string (l_links.Action_view) and last_text.same_string ({STRING_32} "geo:33.7,-84.3?q=a|b"))
			assert ("counted", l_links.link_count = 1)
		end

feature {NONE} -- Navigation helpers

	last_granted: BOOLEAN

	last_action: STRING_32
		attribute
			create Result.make_empty
		end

	note_granted (a_granted: BOOLEAN)
		do
			last_granted := a_granted
		end

	note_state (a_state, a_detail: READABLE_STRING_32)
		do
			last_text := a_state.to_string_32
		end

	note_link (a_action, a_link: READABLE_STRING_32)
		do
			last_action := a_action.to_string_32
			last_text := a_link.to_string_32
		end

feature -- Padding

	test_padding_is_ordered
		local
			l_port: TEST_CONTROL_PORT
			l_controls: PHONE_CONTROLS
			l_button: PHONE_BUTTON
		do
			create l_port.make
			create l_controls.make (l_port)
			create l_button.make (l_controls, {STRING_32} "x", Void)
			l_button.set_padding (4, 8)
			assert ("sent", attached l_port.last_of (Op_padding) as al_o and then al_o.first = 4 and then al_o.second = 8)
		end

feature -- Pictures and menus

	test_image_names_its_asset
		local
			l_port: TEST_CONTROL_PORT
			l_controls: PHONE_CONTROLS
			l_image: PHONE_IMAGE
		do
			create l_port.make
			create l_controls.make (l_port)
			create l_image.make (l_controls, {STRING_32} "logo.png")
			assert ("kind", attached l_port.last_of (Op_new) as al_o and then al_o.first = Control_image)
			assert ("asset sent", attached l_port.last_of (Op_image) as al_o and then al_o.text.same_string ({STRING_32} "logo.png"))
			l_controls.dispatch (event (Kind_control_failed, l_image.id, 0, "logo.png"))
			assert ("a missing file is reported", attached l_image.last_failure)
		end

	test_menu_answers_once
			-- Android reports a choice, and then that the menu closed: only the first counts.
		local
			l_port: TEST_CONTROL_PORT
			l_controls: PHONE_CONTROLS
			l_anchor: PHONE_LABEL
			l_id: INTEGER
		do
			create l_port.make
			create l_controls.make (l_port)
			create l_anchor.make (l_controls, {STRING_32} "x")
			l_controls.show_menu (l_anchor, <<{STRING_32} "One", {STRING_32} "Two">>, agent note_index)
			assert ("items sent", attached l_port.last_of (Op_menu) as al_o and then al_o.text.occurrences (Field_mark) = 1)
			if attached l_port.last_of (Op_menu) as al_o then
				l_id := al_o.first
			end
			last_index := -1
			l_controls.dispatch (event (Kind_control_answered, l_id, 2, ""))
			assert ("chosen", last_index = 2)
			l_controls.dispatch (event (Kind_control_answered, l_id, 0, ""))
			assert ("closing changes nothing", last_index = 2)
		end

feature -- Finishing with controls

	test_discard
		local
			l_port: TEST_CONTROL_PORT
			l_controls: PHONE_CONTROLS
			l_label: PHONE_LABEL
			l_id: INTEGER
		do
			create l_port.make
			create l_controls.make (l_port)
			create l_label.make (l_controls, {STRING_32} "x")
			l_id := l_label.id
			l_label.discard
			assert ("told C", l_port.count_of (Op_discard) = 1)
			assert ("forgotten", l_controls.item (l_id) = Void and l_label.is_discarded)
			l_controls.dispatch (event (Kind_control_clicked, l_id, 0, ""))
			assert ("a late event harms nothing", l_controls.count = 0)
		end

	test_tone_patterns
			-- Notes are "hertz:milliseconds", or with a loudness 1 to 100 after.
		local
			l_port: TEST_CONTROL_PORT
			l_controls: PHONE_CONTROLS
			l_tones: PHONE_TONES
		do
			create l_port.make
			create l_controls.make (l_port)
			create l_tones.make (l_controls)
			assert ("two notes", l_tones.is_valid_pattern ("659:120,880:260"))
			assert ("a rest", l_tones.is_valid_pattern ("880:100,0:50,880:100"))
			assert ("a ping and its faint return", l_tones.is_valid_pattern ("1100:400:80,1100:500:30"))
			assert ("loudness 1 and 100", l_tones.is_valid_pattern ("440:10:1,440:10:100"))
			assert ("silent is no loudness", not l_tones.is_valid_pattern ("440:10:0"))
			assert ("past full", not l_tones.is_valid_pattern ("440:10:101"))
			assert ("four parts", not l_tones.is_valid_pattern ("440:10:50:1"))
			assert ("a word", not l_tones.is_valid_pattern ("440:10:loud"))
			assert ("nothing", not l_tones.is_valid_pattern (""))
		end

	test_back
		local
			l_port: TEST_CONTROL_PORT
			l_controls: PHONE_CONTROLS
			l_id: INTEGER
		do
			create l_port.make
			create l_controls.make (l_port)
			hits := 0
			l_controls.set_on_back (agent count_up)
			if attached l_port.last_of (Op_back) as al_o then
				l_id := al_o.first
			end
			assert ("asked for Back", l_id > 0)
			l_controls.dispatch (event (Kind_control_back, l_id, 0, ""))
			assert ("called", hits = 1)
			l_controls.clear_on_back
			assert ("given back", attached l_port.last_of (Op_back) as al_o and then al_o.first = 0)
			l_controls.dispatch (event (Kind_control_back, l_id, 0, ""))
			assert ("not called after", hits = 1)
		end

feature -- Web

	test_web_answers_each_request_once
			-- Answers go to the request they name, in any order; a second one is ignored.
		local
			l_port: TEST_CONTROL_PORT
			l_controls: PHONE_CONTROLS
			l_web: PHONE_WEB
		do
			create l_port.make
			create l_controls.make (l_port)
			create l_web.make (l_controls)
			create web_answers.make_empty
			l_web.fetch ("https://a.example/x?q=1", "", {STRING_32} "/data/x", agent web_told ("x", ?, ?))
			assert ("got wire", attached l_port.last_of (Op_call) as al_o and then al_o.text.ends_with ({STRING_32} "get%N1%Nhttps://a.example/x?q=1%N/data/x%N0%N0"))
			l_web.send_part ("https://a.example/y", "X-Key: k%NX-Name: a b", {STRING_32} "/data/y", 5_000_000_000, 12, agent web_told ("y", ?, ?))
			assert ("sent wire", attached l_port.last_of (Op_call) as al_o and then al_o.text.ends_with ({STRING_32} "post%N2%Nhttps://a.example/y%N/data/y%N5000000000%N12%NX-Key: k%NX-Name: a b"))
			assert ("two waiting", l_web.waiting_count = 2)
			l_controls.dispatch (event (Kind_control_called, l_web.id, 0, "onWeb|2|200|kept|12"))
			l_controls.dispatch (event (Kind_control_called, l_web.id, 0, "onWeb|2|200|again"))
			l_controls.dispatch (event (Kind_control_called, l_web.id, 0, "onWeb|1|0|offline"))
			l_controls.dispatch (event (Kind_control_called, l_web.id, 0, "onWeb|nonsense"))
			assert ("each once", web_answers.same_string ("y 200 kept|12;x 0 offline;"))
			assert ("none waiting", l_web.waiting_count = 0)
		end

	test_web_refuses_bad_input
			-- Only https, no blanks or new lines in an address, and whole header lines.
		local
			l_port: TEST_CONTROL_PORT
			l_controls: PHONE_CONTROLS
			l_web: PHONE_WEB
		do
			create l_port.make
			create l_controls.make (l_port)
			create l_web.make (l_controls)
			assert ("https", l_web.is_secure_url ("https://a.example/"))
			assert ("not http", not l_web.is_secure_url ("http://a.example/"))
			assert ("not empty", not l_web.is_secure_url ("https://"))
			assert ("no blank", not l_web.is_secure_url ("https://a.example/a b"))
			assert ("no line", not l_web.is_secure_url ("https://a.example/%Npost"))
			assert ("no headers", l_web.are_headers (""))
			assert ("two headers", l_web.are_headers ("A: 1%NB: 2"))
			assert ("no name", not l_web.are_headers (": 1"))
			assert ("blank line", not l_web.are_headers ("A: 1%N%NB: 2"))
			assert ("no return", not l_web.are_headers ("A: 1%R%NB: 2"))
			assert ("host", l_web.is_host ("10.0.0.5") and l_web.is_host ("home.example"))
			assert ("not a host", not (l_web.is_host ("") or l_web.is_host ("a/b") or l_web.is_host ("a:1") or l_web.is_host ("u@a") or l_web.is_host ("a%Nb")))
			l_web.trust_only ("10.0.0.5", {STRING_32} "/data/home.pem")
			assert ("trust wire", attached l_port.last_of (Op_call) as al_o and then al_o.text.ends_with ({STRING_32} "10.0.0.5%N/data/home.pem"))
			assert ("path", l_web.is_path ({STRING_32} "/data/a b") and not l_web.is_path ({STRING_32} "") and not l_web.is_path ({STRING_32} "a%Nb"))
		end

feature -- Updater

	test_updater
			-- Only a whole checksum and path go out; what comes back is told as it is.
		local
			l_port: TEST_CONTROL_PORT
			l_controls: PHONE_CONTROLS
			l_updater: PHONE_UPDATER
			l_sum: STRING_8
		do
			create l_port.make
			create l_controls.make (l_port)
			create l_updater.make (l_controls)
			create web_answers.make_empty
			l_updater.set_on_told (agent updater_told)
			create l_sum.make_filled ('a', 64)
			assert ("checksum", l_updater.is_sha256 (l_sum))
			assert ("too short", not l_updater.is_sha256 (l_sum.substring (1, 63)))
			assert ("not hexadecimal", not l_updater.is_sha256 (l_sum.substring (1, 63) + "g"))
			assert ("path", l_updater.is_path ({STRING_32} "/data/a.apk") and not l_updater.is_path ({STRING_32} "a%Nb") and not l_updater.is_path ({STRING_32} ""))
			l_updater.install ({STRING_32} "/data/a.apk", l_sum)
			assert ("wire", attached l_port.last_of (Op_call) as al_o and then al_o.text.ends_with (l_sum.to_string_32 + {STRING_32} "%N/data/a.apk"))
			l_controls.dispatch (event (Kind_control_called, l_updater.id, 0, "onUpdate|allowed|"))
			l_controls.dispatch (event (Kind_control_called, l_updater.id, 0, "onUpdate|failed|a|b"))
			l_controls.dispatch (event (Kind_control_called, l_updater.id, 0, "onUpdate"))
			assert ("told", web_answers.same_string ("allowed:;failed:a|b;"))
		end

	updater_told (a_word, a_detail: READABLE_STRING_32)
		do
			web_answers.append_string_general (a_word)
			web_answers.append_character (':')
			web_answers.append_string_general (a_detail)
			web_answers.append_character (';')
		end

feature -- Overlay

	test_overlay
			-- The buttons go out as one list; what comes back is told as it is.
		local
			l_port: TEST_CONTROL_PORT
			l_controls: PHONE_CONTROLS
			l_overlay: PHONE_OVERLAY
		do
			create l_port.make
			create l_controls.make (l_port)
			create l_overlay.make (l_controls)
			create web_answers.make_empty
			l_overlay.set_on_told (agent updater_told)
			assert ("codes", l_overlay.is_code ("go") and not l_overlay.is_code ("") and not l_overlay.is_code ("a|b"))
			assert ("labels", l_overlay.is_label ({STRING_32} "+1 | 2") and not l_overlay.is_label ({STRING_32} "a%Nb"))
			l_overlay.add_button ("S", {STRING_32} "At store", 0xFF1A73E8)
			l_overlay.add_button ("O", {STRING_32} "+1", 0xFF5F6368)
			l_overlay.show_buttons
			assert ("wire", attached l_port.last_of (Op_call) as al_o and then al_o.text.ends_with ({STRING_32} "S|#FF1A73E8|At store%NO|#FF5F6368|+1"))
			l_overlay.set_clock (1_798_900_000_000)
			assert ("clock", attached l_port.last_of (Op_call) as al_o and then al_o.text.ends_with ({STRING_32} "1798900000000"))
			l_controls.dispatch (event (Kind_control_called, l_overlay.id, 0, "onOverlay|shown|"))
			assert ("shown", l_overlay.is_shown)
			l_controls.dispatch (event (Kind_control_called, l_overlay.id, 0, "onOverlay|tap|S"))
			l_controls.dispatch (event (Kind_control_called, l_overlay.id, 0, "onOverlay|failed|not allowed"))
			assert ("not shown", not l_overlay.is_shown)
			assert ("told", web_answers.same_string ("shown:;tap:S;failed:not allowed;"))
		end

feature -- Pictures

	test_pictures_answer_each_request_once
			-- The pixels come with a good answer, a null pointer with a bad one, each once.
		local
			l_port: TEST_CONTROL_PORT
			l_controls: PHONE_CONTROLS
			l_pictures: PHONE_PICTURES
		do
			create l_port.make
			create l_controls.make (l_port)
			create l_pictures.make (l_controls)
			create web_answers.make_empty
			l_pictures.read ({STRING_32} "/data/a.webp", 8, 4, agent picture_told ("a", ?))
			assert ("wire", attached l_port.last_of (Op_call) as al_o and then (al_o.text.has_substring ({STRING_32} "1%N") and al_o.text.ends_with ({STRING_32} "%N8%N4%N/data/a.webp")))
			l_pictures.read ({STRING_32} "/data/b.webp", 1, 1, agent picture_told ("b", ?))
			assert ("two waiting", l_pictures.waiting_count = 2)
			l_controls.dispatch (event (Kind_control_called, l_pictures.id, 0, "onPicture|1|1"))
			l_controls.dispatch (event (Kind_control_called, l_pictures.id, 0, "onPicture|1|1"))
			l_controls.dispatch (event (Kind_control_called, l_pictures.id, 0, "onPicture|2|0"))
			l_controls.dispatch (event (Kind_control_called, l_pictures.id, 0, "onPicture|x"))
			assert ("each once", web_answers.same_string ("a True;b False;"))
			assert ("none waiting", l_pictures.waiting_count = 0)
		end

	picture_told (a_name: STRING; a_pixels: POINTER)
		do
			web_answers.append (a_name + " " + (a_pixels /= default_pointer).out + ";")
		end

feature {NONE} -- Web support

	web_answers: STRING
			-- What the requests heard, in order.
		attribute
			create Result.make_empty
		end

	web_told (a_name: STRING; a_status: INTEGER; a_detail: READABLE_STRING_32)
		do
			web_answers.append (a_name + " " + a_status.out + " " + a_detail.to_string_8 + ";")
		end

feature {NONE} -- Helpers

	event (a_kind, a_id, a_x: INTEGER; a_text: STRING_8): PHONE_EVENT
		do
			create Result.make_control (a_kind, a_id, a_x, 0, a_text.to_string_32, 1)
		end

	control_event (a_kind, a_id, a_x, a_y: INTEGER): PHONE_EVENT
		do
			create Result.make_control (a_kind, a_id, a_x, a_y, {STRING_32} "", 1)
		end

	hits, last_index, last_width, last_height: INTEGER

	last_x, last_y: REAL_64

	last_answer: BOOLEAN

	last_text: READABLE_STRING_32
		attribute
			Result := {STRING_32} ""
		end

	count_up
		do
			hits := hits + 1
		end

	note_index (a_index: INTEGER)
		do
			last_index := a_index
		end

	note_answer (a_yes: BOOLEAN)
		do
			hits := hits + 1
			last_answer := a_yes
		end

	note_text (a_text: READABLE_STRING_32)
		do
			last_text := a_text
		end

	note_paint (a_painter: PHONE_PAINTER; a_width, a_height: INTEGER)
		do
			last_width := a_width
			last_height := a_height
		end

	note_pinch (a_factor: REAL_64)
		do
			last_pinch := a_factor
		end

	last_pinch: REAL_64

	note_finger (a_x, a_y: REAL_64)
		do
			last_x := a_x
			last_y := a_y
		end

	row_text (a_row: INTEGER): READABLE_STRING_32
		do
			Result := a_row.out.to_string_32
		end

end
