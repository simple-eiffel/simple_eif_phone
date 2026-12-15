note
	description: "[
		A place to draw with OpenGL ES 3. Needs `gl = true' under [android] in
		eifphone.toml, which needs `controls = true'. When `is_ready', the view's GL
		context is current on the Eiffel thread: draw with GL, then `swap'.

		The context lives as long as the app, so GL objects made in it last. The
		surface comes and goes (first show, Home and back, rotation): `on_ready'
		hears each new one with its size in pixels, and `on_lost' hears it go.
		Fingers and pinches are heard as on any surface (PHONE_SURFACE_CONTROL).
		An app that animates draws whenever no event waits:

			from until phone.lifecycle.is_destroyed loop
				phone.poll_event (0)
				if not phone.last_event.is_none then
					controls.dispatch (phone.last_event)
				elseif view.is_ready then
					draw; view.swap      -- swap waits for the screen's refresh
				else
					phone.wait_for_event
					controls.dispatch (phone.last_event)   -- or the next poll loses it
				end
			end
	]"
	author: "Larry Rix"

class
	PHONE_GL_VIEW

inherit
	PHONE_SURFACE_CONTROL
		redefine
			handle_own
		end

create
	make

feature {NONE} -- Initialization

	make (a_controls: PHONE_CONTROLS)
			-- A view with no surface yet.
		do
			make_control (a_controls, Control_canvas, Void)
		ensure
			mine: controls = a_controls
			not_ready: not is_ready
		end

feature -- Access

	width, height: INTEGER
			-- Size of the surface in pixels, once `is_ready'.

	frame_count: INTEGER
			-- Frames shown by `swap'.

	egl_error: INTEGER
			-- EGL's error code from the last step that failed; 0 if none has.

	on_ready: detachable PROCEDURE [TUPLE [width: INTEGER; height: INTEGER]]

	on_lost: detachable PROCEDURE

feature -- Status

	is_ready: BOOLEAN
			-- Is there a surface, with the context current on it?

feature -- Element change

	set_on_ready (a_action: PROCEDURE [TUPLE [width: INTEGER; height: INTEGER]])
			-- `a_action' hears each new surface's size, with the context current.
		do
			on_ready := a_action
		ensure
			set: on_ready = a_action
		end

	set_on_lost (a_action: PROCEDURE)
			-- `a_action' hears that the surface went.
		do
			on_lost := a_action
		ensure
			set: on_lost = a_action
		end

feature -- Commands

	swap
			-- Show what was drawn. Waits for the screen's next refresh.
		require
			ready: is_ready
		do
			if c_swap (display, surface) /= 0 then
				frame_count := frame_count + 1
			else
				egl_error := c_error
				release_surface
			end
		end

feature {NONE} -- Implementation

	handle_own (a_event: PHONE_EVENT)
		do
			inspect a_event.kind
			when Kind_control_canvas_ready then
				connect
			when Kind_control_canvas_lost then
				release_surface
				if attached on_lost as al_action then
					al_action.call ([])
				end
			else
				handle_finger (a_event)
			end
		end

	connect
			-- Make the context current on the canvas's new surface, then tell `on_ready'.
		do
			release_surface
			if display = default_pointer then
				display := c_display
			end
			if display /= default_pointer and config = default_pointer then
				config := c_config (display)
			end
			if config /= default_pointer and context = default_pointer then
				context := c_context (display, config)
			end
			if context /= default_pointer then
				window := c_window (id)
			end
			if window /= default_pointer then
				surface := c_surface (display, config, window)
			end
			if surface /= default_pointer and then c_make_current (display, surface, context) /= 0 then
				is_ready := True
				width := c_surface_size (display, surface, True)
				height := c_surface_size (display, surface, False)
				if attached on_ready as al_action then
					al_action.call ([width, height])
				end
			else
				egl_error := c_error
			end
		end

	release_surface
			-- Let go of the surface and its window; keep the context.
		do
			if surface /= default_pointer then
				c_release_current (display)
				c_destroy_surface (display, surface)
				surface := default_pointer
			end
			if window /= default_pointer then
				c_release_window (window)
				window := default_pointer
			end
			is_ready := False
		ensure
			not_ready: not is_ready
			no_surface: surface = default_pointer and window = default_pointer
		end

	display, config, context, surface, window: POINTER
			-- EGL's handles and Android's window. Kept here, not in C statics: inline C
			-- statics fork per generated C file.

feature {NONE} -- EGL

	c_display: POINTER
		external "C inline use <EGL/egl.h>"
		alias "[
			EGLDisplay d = eglGetDisplay(EGL_DEFAULT_DISPLAY);
			if (d == EGL_NO_DISPLAY || !eglInitialize(d, NULL, NULL)) return NULL;
			return (EIF_POINTER) d;
		]"
		end

	c_config (a_display: POINTER): POINTER
			-- RGB 8 bits, depth 24, OpenGL ES 3; four samples where the phone has them.
		external "C inline use <EGL/egl.h>"
		alias "[
			EGLConfig c = NULL;
			EGLint n = 0;
			EGLint sampled[] = { EGL_RENDERABLE_TYPE, EGL_OPENGL_ES3_BIT, EGL_SURFACE_TYPE, EGL_WINDOW_BIT,
				EGL_RED_SIZE, 8, EGL_GREEN_SIZE, 8, EGL_BLUE_SIZE, 8, EGL_DEPTH_SIZE, 24,
				EGL_SAMPLE_BUFFERS, 1, EGL_SAMPLES, 4, EGL_NONE };
			EGLint plain[] = { EGL_RENDERABLE_TYPE, EGL_OPENGL_ES3_BIT, EGL_SURFACE_TYPE, EGL_WINDOW_BIT,
				EGL_RED_SIZE, 8, EGL_GREEN_SIZE, 8, EGL_BLUE_SIZE, 8, EGL_DEPTH_SIZE, 24, EGL_NONE };
			if (!eglChooseConfig((EGLDisplay) $a_display, sampled, &c, 1, &n) || n < 1) {
				n = 0;
				if (!eglChooseConfig((EGLDisplay) $a_display, plain, &c, 1, &n) || n < 1) return NULL;
			}
			return (EIF_POINTER) c;
		]"
		end

	c_context (a_display, a_config: POINTER): POINTER
		external "C inline use <EGL/egl.h>"
		alias "[
			EGLint attributes[] = { EGL_CONTEXT_CLIENT_VERSION, 3, EGL_NONE };
			EGLContext x = eglCreateContext((EGLDisplay) $a_display, (EGLConfig) $a_config, EGL_NO_CONTEXT, attributes);
			return x == EGL_NO_CONTEXT ? NULL : (EIF_POINTER) x;
		]"
		end

	c_window (a_id: INTEGER): POINTER
		external "C inline use %"sephone.h%""
		alias "return (EIF_POINTER) sephone_canvas_window((int) $a_id);"
		end

	c_surface (a_display, a_config, a_window: POINTER): POINTER
		external "C inline use <EGL/egl.h>"
		alias "[
			EGLSurface s = eglCreateWindowSurface((EGLDisplay) $a_display, (EGLConfig) $a_config, (EGLNativeWindowType) $a_window, NULL);
			return s == EGL_NO_SURFACE ? NULL : (EIF_POINTER) s;
		]"
		end

	c_make_current (a_display, a_surface, a_context: POINTER): INTEGER
		external "C inline use <EGL/egl.h>"
		alias "return eglMakeCurrent((EGLDisplay) $a_display, (EGLSurface) $a_surface, (EGLSurface) $a_surface, (EGLContext) $a_context) ? 1 : 0;"
		end

	c_release_current (a_display: POINTER)
		external "C inline use <EGL/egl.h>"
		alias "eglMakeCurrent((EGLDisplay) $a_display, EGL_NO_SURFACE, EGL_NO_SURFACE, EGL_NO_CONTEXT);"
		end

	c_destroy_surface (a_display, a_surface: POINTER)
		external "C inline use <EGL/egl.h>"
		alias "eglDestroySurface((EGLDisplay) $a_display, (EGLSurface) $a_surface);"
		end

	c_release_window (a_window: POINTER)
		external "C inline use <android/native_window.h>"
		alias "ANativeWindow_release((ANativeWindow *) $a_window);"
		end

	c_swap (a_display, a_surface: POINTER): INTEGER
		external "C inline use <EGL/egl.h>"
		alias "return eglSwapBuffers((EGLDisplay) $a_display, (EGLSurface) $a_surface) ? 1 : 0;"
		end

	c_surface_size (a_display, a_surface: POINTER; a_width: BOOLEAN): INTEGER
		external "C inline use <EGL/egl.h>"
		alias "[
			EGLint v = 0;
			eglQuerySurface((EGLDisplay) $a_display, (EGLSurface) $a_surface, $a_width ? EGL_WIDTH : EGL_HEIGHT, &v);
			return (EIF_INTEGER) v;
		]"
		end

	c_error: INTEGER
		external "C inline use <EGL/egl.h>"
		alias "return (EIF_INTEGER) eglGetError();"
		end

invariant
	ready_has_surface: is_ready implies surface /= default_pointer
	size_not_negative: width >= 0 and height >= 0

end
