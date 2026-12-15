note
	description: "[
		What a drawing surface hears from fingers: one finger coming down,
		moving and lifting (at x and y, in density-independent pixels), and two
		fingers pinching (the size change since the last pinch event, above 1
		spreading, below 1 closing). Shared by PHONE_CANVAS and PHONE_GL_VIEW,
		which are both Android SurfaceViews behind one Java listener.

		While two fingers pinch, the one-finger moves are not reported, so a
		pinch is never also a drag.
	]"
	author: "Larry Rix"

deferred class
	PHONE_SURFACE_CONTROL

inherit
	PHONE_CONTROL

feature -- Access

	on_press, on_sweep, on_release: detachable PROCEDURE [TUPLE [REAL_64, REAL_64]]
			-- The finger came down, moved, or lifted, at x and y.

	on_pinch: detachable PROCEDURE [TUPLE [factor: REAL_64]]
			-- Two fingers spread (`factor' above 1) or closed (below 1) since the last pinch event.

feature -- Element change

	set_on_press (a_action: PROCEDURE [TUPLE [REAL_64, REAL_64]])
		do
			on_press := a_action
		ensure
			set: on_press = a_action
		end

	set_on_sweep (a_action: PROCEDURE [TUPLE [REAL_64, REAL_64]])
		do
			on_sweep := a_action
		ensure
			set: on_sweep = a_action
		end

	set_on_release (a_action: PROCEDURE [TUPLE [REAL_64, REAL_64]])
		do
			on_release := a_action
		ensure
			set: on_release = a_action
		end

	set_on_pinch (a_action: PROCEDURE [TUPLE [factor: REAL_64]])
		do
			on_pinch := a_action
		ensure
			set: on_pinch = a_action
		end

feature -- Constants

	Pinch_scale: INTEGER = 10000
			-- A pinch event's `x' is its factor times this.

feature {NONE} -- Implementation

	handle_finger (a_event: PHONE_EVENT)
			-- Report a finger event to its action; ignore any other event.
		do
			inspect a_event.kind
			when Kind_control_pressed then
				finger (on_press, a_event)
			when Kind_control_swept then
				finger (on_sweep, a_event)
			when Kind_control_released then
				finger (on_release, a_event)
			when Kind_control_pinched then
				if a_event.x > 0 and then attached on_pinch as al_action then
					al_action.call ([a_event.x / Pinch_scale])
				end
			else
			end
		end

	finger (a_action: detachable PROCEDURE [TUPLE [REAL_64, REAL_64]]; a_event: PHONE_EVENT)
			-- Report the finger's place to `a_action'.
		do
			if attached a_action as al_action then
				al_action.call ([controls.to_measure (a_event.x), controls.to_measure (a_event.y)])
			end
		end

end
