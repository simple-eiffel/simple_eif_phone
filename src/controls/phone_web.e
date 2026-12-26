note
	description: "[
		Gets files from the internet and sends parts of files to it, off the drawing thread.
		HTTPS only. Needs `internet = true' under [android] in eifphone.toml. Make one and keep it.

			create web.make (phone.controls)
			web.fetch ("https://api.weather.gov/alerts/active?area=GA", "", path, agent on_got)
			web.send_part (url, "X-Key: abc", log_path, 4096, 1000, agent on_sent)
			web.cancel

		Every request is answered exactly once, with a status and its detail:
			200 to 299	done; the detail is the file's size in bytes, or what the server said to a send
			other		the server's refusal, such as 404 or 429; nothing is written
			0			no answer: "offline", "timeout", "secure" (the server's certificate),
						"address", "header", "file", "large" (over 64 megabytes),
						"canceled" or "error" and its kind
		A redirect is not followed: it is told as its status (301, 302 ...), so what a header
		holds never goes to a server the app did not name.

		A server of one's own, whose certificate no public authority signed:
			web.trust_only ("10.0.0.5", certificate_path)
		From then on that certificate, and no other, is taken from that host.
	]"
	author: "Larry Rix"

class
	PHONE_WEB

inherit
	PHONE_CONTROL

create
	make

feature {NONE} -- Initialization

	make (a_controls: PHONE_CONTROLS)
			-- Nothing asked yet.
		do
			create waiting.make (8)
			make_control (a_controls, Control_any, Web_class)
			listen ("setOnWebListener", agent told)
		ensure
			mine: controls = a_controls
			idle: waiting_count = 0
		end

feature -- Status

	waiting_count: INTEGER
			-- How many requests are not yet answered?
		do
			Result := waiting.count
		ensure
			not_negative: Result >= 0
		end

	is_secure_url (a_url: READABLE_STRING_8): BOOLEAN
			-- Is `a_url' an https address of plain, printing characters?
		do
			Result := a_url.count > Scheme.count and then a_url.starts_with (Scheme) and then is_printing (a_url, False)
		end

	are_headers (a_headers: READABLE_STRING_8): BOOLEAN
			-- Is `a_headers' empty, or lines of "Name: value"?
		do
			Result := a_headers.is_empty or else
				(is_printing (a_headers, True) and then
				across a_headers.split ('%N') as ic all ic.index_of (':', 1) > 1 end)
		end

	is_path (a_path: READABLE_STRING_32): BOOLEAN
			-- Can `a_path' be sent as a file's place?
		do
			Result := not a_path.is_empty and not a_path.has ('%N') and not a_path.has ('%U')
		end

	is_host (a_host: READABLE_STRING_8): BOOLEAN
			-- Is `a_host' a server's name or number alone, without port or path?
		do
			Result := not a_host.is_empty and then is_printing (a_host, False)
				and then not (a_host.has ('/') or a_host.has (':') or a_host.has ('@') or a_host.has ('?') or a_host.has ('#'))
		end

feature -- Commands

	trust_only_as (a_host: READABLE_STRING_8; a_path: READABLE_STRING_32; a_named: READABLE_STRING_8)
			-- As `trust_only', for a server reached at a second address: its certificate must
			-- name `a_named', not `a_host'.
		require
			hosts_valid: is_host (a_host) and is_host (a_named)
			path_valid: is_path (a_path)
		do
			if is_host (a_host) and is_path (a_path) and is_host (a_named) then
				call_text ("trustOnly", a_host.to_string_32 + {STRING_32} "%N" + a_path.to_string_32 + {STRING_32} "%N" + a_named.to_string_32)
			end
		end

	trust_only (a_host: READABLE_STRING_8; a_path: READABLE_STRING_32)
			-- From `a_host' take the certificate in the file `a_path' (PEM), and no other, from now
			-- on. It must still name `a_host' and be in date. A file that cannot be read means that
			-- `a_host' is not trusted at all: requests to it are answered 0, "secure".
		require
			host_valid: is_host (a_host)
			path_valid: is_path (a_path)
		do
			if is_host (a_host) and is_path (a_path) then
				call_text ("trustOnly", a_host.to_string_32 + {STRING_32} "%N" + a_path.to_string_32)
			end
		end

	fetch (a_url, a_headers: READABLE_STRING_8; a_path: READABLE_STRING_32; a_action: PROCEDURE [TUPLE [status: INTEGER; detail: READABLE_STRING_32]])
			-- Get `a_url' into the file `a_path', which appears, or is replaced, only when whole.
		require
			secure_url: is_secure_url (a_url)
			headers_valid: are_headers (a_headers)
			path_valid: is_path (a_path)
		do
			ask_web ("get", a_url, a_headers, a_path, 0, 0, a_action)
		ensure
			one_more: waiting_count = old waiting_count + 1
		end

	send_part (a_url, a_headers: READABLE_STRING_8; a_path: READABLE_STRING_32; a_offset: INTEGER_64; a_count: INTEGER; a_action: PROCEDURE [TUPLE [status: INTEGER; detail: READABLE_STRING_32]])
			-- Post `a_count' bytes of the file `a_path', from byte `a_offset' (0 is the first).
		require
			secure_url: is_secure_url (a_url)
			headers_valid: are_headers (a_headers)
			path_valid: is_path (a_path)
			offset_valid: a_offset >= 0
			count_valid: 1 <= a_count and a_count <= Most_sent
		do
			ask_web ("post", a_url, a_headers, a_path, a_offset, a_count, a_action)
		ensure
			one_more: waiting_count = old waiting_count + 1
		end

	cancel
			-- Give up on everything asked so far. Each request is still answered, once.
		do
			call ("cancelAll")
		end

feature -- Constants

	Most_sent: INTEGER = 4_194_304
			-- The largest part one `send_part' takes, in bytes.

feature {NONE} -- Implementation

	ask_web (a_verb, a_url, a_headers: READABLE_STRING_8; a_path: READABLE_STRING_32; a_offset: INTEGER_64; a_count: INTEGER; a_action: PROCEDURE [TUPLE [status: INTEGER; detail: READABLE_STRING_32]])
			-- Order one request. What came from outside is checked here too, since a lean build
			-- has no preconditions: a bad address, header or path goes out blank, and is refused.
		local
			l_wire: STRING_32
		do
			last_request := last_request + 1
			waiting.force (a_action, last_request)
			create l_wire.make (a_url.count + a_path.count + a_headers.count + 40)
			l_wire.append_string_general (a_verb)
			l_wire.append_character ('%N')
			l_wire.append_integer (last_request)
			l_wire.append_character ('%N')
			if is_secure_url (a_url) then
				l_wire.append_string_general (a_url)
			end
			l_wire.append_character ('%N')
			if is_path (a_path) then
				l_wire.append (a_path)
			end
			l_wire.append_character ('%N')
			l_wire.append_integer_64 (a_offset)
			l_wire.append_character ('%N')
			l_wire.append_integer (a_count)
			if are_headers (a_headers) then
				if not a_headers.is_empty then
					l_wire.append_character ('%N')
					l_wire.append_string_general (a_headers)
				end
			else
				l_wire.append_string_general ("%N:")
			end
			call_text ("ask", l_wire)
		end

	told (a_words: READABLE_STRING_32)
			-- "onWeb|request|status|detail"; the detail may hold more '|'.
		local
			l_first, l_second, l_third, l_request: INTEGER
			l_number, l_status: READABLE_STRING_32
		do
			l_first := a_words.index_of ('|', 1)
			l_second := a_words.index_of ('|', l_first + 1)
			l_third := a_words.index_of ('|', l_second + 1)
			if 0 < l_first and l_first < l_second and l_second < l_third then
				l_number := a_words.substring (l_first + 1, l_second - 1)
				l_status := a_words.substring (l_second + 1, l_third - 1)
				if l_number.is_integer and l_status.is_integer then
					l_request := l_number.to_integer
					if attached waiting.item (l_request) as al_action then
						waiting.remove (l_request)
						al_action.call ([l_status.to_integer, a_words.substring (l_third + 1, a_words.count)])
					end
				end
			end
		end

	is_printing (a_text: READABLE_STRING_8; a_with_lines: BOOLEAN): BOOLEAN
			-- Has `a_text' only printing ASCII, no blank unless `a_with_lines' (which allows new lines too)?
		local
			i: INTEGER
			c: CHARACTER_8
		do
			from
				i := 1
				Result := True
			until
				i > a_text.count or not Result
			loop
				c := a_text [i]
				Result := ('!' <= c and c <= '~') or (a_with_lines and (c = ' ' or c = '%N'))
				i := i + 1
			variant
				a_text.count - i + 1
			end
		end

	waiting: HASH_TABLE [PROCEDURE [TUPLE [status: INTEGER; detail: READABLE_STRING_32]], INTEGER]
			-- What to tell, by request number.

	last_request: INTEGER

	Scheme: STRING_8 = "https://"

	Web_class: STRING_32 = "io.github.simple_eiffel.eifphone.EifPhoneWeb"

end
